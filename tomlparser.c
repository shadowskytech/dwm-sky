/* See LICENSE file for copyright and license details.
 * Minimal TOML parser for dwm-sky hot-reload configuration.
 */
#include "tomlparser.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <ctype.h>

static char *
strtrim(char *s)
{
	while (isspace((unsigned char)*s)) s++;
	if (*s) {
		char *e = s + strlen(s) - 1;
		while (e > s && isspace((unsigned char)*e)) *e-- = '\0';
	}
	return s;
}

static int
is_valid_key(const char *s, int len)
{
	if (len <= 0 || len >= TOML_MAX_STR)
		return 0;
	for (int i = 0; i < len; i++) {
		unsigned char c = (unsigned char)s[i];
		if (!(isalnum(c) || c == '_' || c == '-'))
			return 0;
	}
	return 1;
}

static int
is_valid_section(const char *s, int len)
{
	if (len <= 0 || len >= TOML_MAX_STR)
		return 0;
	for (int i = 0; i < len; i++) {
		unsigned char c = (unsigned char)s[i];
		if (!(isalnum(c) || c == '_' || c == '-' || c == '.'))
			return 0;
	}
	return 1;
}

static int
rest_is_blank_or_comment(const char *p)
{
	while (isspace((unsigned char)*p)) p++;
	return (*p == '\0' || *p == '#');
}

static void
strip_inline_comment(char *v)
{
	int in_str = 0;
	for (char *cp = v; *cp; cp++) {
		if (in_str && *cp == '\\' && *(cp + 1)) {
			cp++;
			continue;
		}
		if (*cp == '"')
			in_str = !in_str;
		else if (!in_str && *cp == '#') {
			*cp = '\0';
			break;
		}
	}
}

int
toml_table_count(const TomlDoc *doc, const char *section)
{
	int max = -1, i;
	for (i = 0; i < doc->n; i++)
		if (doc->entries[i].table_idx >= 0
		    && strcmp(doc->entries[i].section, section) == 0
		    && doc->entries[i].table_idx > max)
			max = doc->entries[i].table_idx;
	return max + 1;
}

/* ── Inline string un-escaping ───────────────────────────────────────────── */
/* Copies unescaped content from src (pointing just after opening '"') into
 * dst, stopping before the closing '"'.  Returns pointer to the closing '"'
 * (or end-of-string if unterminated). */
static const char *
unescape_into(const char *src, char *dst, int maxlen)
{
	int si = 0;
	while (*src && *src != '"') {
		char ch;
		if (*src == '\\' && *(src + 1)) {
			src++;
			switch (*src) {
			case 'n':  ch = '\n'; break;
			case 't':  ch = '\t'; break;
			case '\\': ch = '\\'; break;
			case '"':  ch = '"';  break;
			default:   ch = *src; break;
			}
		} else {
			ch = *src;
		}
		if (si < maxlen - 1)
			dst[si++] = ch;
		src++;
	}
	dst[si] = '\0';
	return src; /* points to closing '"' or '\0' */
}

static int
parse_scalar_unquoted(const char *v, TomlValue *val)
{
	if (!*v)
		return 0;
	if (strcmp(v, "true") == 0 || strcmp(v, "false") == 0) {
		val->type = TOML_STRING;
		snprintf(val->s, TOML_MAX_STR, "%s", v);
		return 1;
	}
	char *ep;
	long iv = strtol(v, &ep, 10);
	if (ep != v && *ep == '\0') {
		val->type = TOML_INT;
		val->i = iv;
		return 1;
	}
	double dv = strtod(v, &ep);
	if (ep != v && *ep == '\0') {
		val->type = TOML_FLOAT;
		val->d = dv;
		return 1;
	}
	return 0;
}

static const char *
parse_string_array(const char *p, TomlValue *val, int *ok)
{
	*ok = 0;
	val->type = TOML_ARRAY;
	val->a.len = 0;
	p++; /* skip '[' */
	while (*p) {
		while (isspace((unsigned char)*p)) p++;
		if (*p == ']') {
			p++;
			*ok = 1;
			return p;
		}
		if (*p != '"' || val->a.len >= TOML_MAX_ARR)
			return p;
		char *dst = val->a.items[val->a.len];
		p = unescape_into(p + 1, dst, TOML_MAX_STR);
		if (*p != '"')
			return p;
		p++; /* skip closing '"' */
		val->a.len++;
		while (isspace((unsigned char)*p)) p++;
		if (*p == ',') {
			p++;
		} else if (*p != ']') {
			return p;
		}
	}
	return p;
}

/* ── Inline table parser ─────────────────────────────────────────────────── */
/* Parses key=value pairs from content between { and }.
 * p points to first character *after* the opening '{'.
 * Returns pointer to first character *after* the closing '}'.
 * Sets *ok = 1 on success, 0 on syntax error or entry overflow. */
static const char *
parse_inline_table(const char *p, TomlDoc *doc, const char *section, int tidx, int *ok)
{
	*ok = 0;
	while (*p) {
		while (isspace((unsigned char)*p)) p++;
		if (*p == '}') {
			p++;
			*ok = 1;
			return p;
		}
		if (doc->n >= TOML_MAX_ENTRIES) {
			fprintf(stderr, "dwm: toml_parse: exceeded TOML_MAX_ENTRIES (%d)\n",
			        TOML_MAX_ENTRIES);
			return p;
		}

		/* key (unquoted identifier) */
		const char *kstart = p;
		while (*p && *p != '=' && !isspace((unsigned char)*p) && *p != '}') p++;
		int klen = (int)(p - kstart);
		if (!is_valid_key(kstart, klen))
			return p;
		while (isspace((unsigned char)*p)) p++;
		if (*p != '=')
			return p;
		p++; /* skip '=' */
		while (isspace((unsigned char)*p)) p++;

		TomlEntry *ent = &doc->entries[doc->n];
		strncpy(ent->section, section, TOML_MAX_STR - 1);
		ent->section[TOML_MAX_STR - 1] = '\0';
		ent->table_idx = tidx;
		strncpy(ent->key, kstart, (size_t)klen);
		ent->key[klen] = '\0';

		if (*p == '"') {
			ent->val.type = TOML_STRING;
			p = unescape_into(p + 1, ent->val.s, TOML_MAX_STR);
			if (*p != '"')
				return p;
			p++; /* skip closing quote */
		} else if (*p == '[') {
			int arr_ok = 0;
			p = parse_string_array(p, &ent->val, &arr_ok);
			if (!arr_ok)
				return p;
		} else {
			char nbuf[64];
			int ni = 0;
			while (*p && *p != ',' && *p != '}' && !isspace((unsigned char)*p) && ni < 63)
				nbuf[ni++] = *p++;
			nbuf[ni] = '\0';
			if (*p && *p != ',' && *p != '}' && !isspace((unsigned char)*p))
				return p;
			if (!parse_scalar_unquoted(nbuf, &ent->val))
				return p;
		}
		doc->n++;

		while (isspace((unsigned char)*p)) p++;
		if (*p == ',') {
			p++;
		} else if (*p != '}') {
			return p;
		}
	}
	return p;
}

int
toml_parse(const char *path, TomlDoc *doc)
{
	FILE *f = fopen(path, "r");
	if (!f) return 0;
	doc->n = 0;
	char line[4096];
	char cur_section[TOML_MAX_STR] = "";
	int  cur_tidx = -1;

	/* multi-line array-of-inline-tables state (compact format: key = [...]) */
	int  ml_active = 0;
	char ml_section[TOML_MAX_STR] = "";
	int  ml_tidx   = 0;

	while (fgets(line, sizeof(line), f)) {
		char *p = strtrim(line);

		/* ── multi-line array mode ── */
		if (ml_active) {
			if (!*p || *p == '#') continue;
			if (p[0] == ']') {
				if (!rest_is_blank_or_comment(p + 1)) goto fail;
				ml_active = 0;
				continue;
			}
			const char *sp = p;
			while (*sp) {
				while (isspace((unsigned char)*sp) || *sp == ',') sp++;
				if (!*sp || *sp == '#') break;
				if (*sp == ']') {
					if (!rest_is_blank_or_comment(sp + 1)) goto fail;
					ml_active = 0;
					break;
				}
				if (*sp != '{') goto fail;
				int ok = 0;
				sp = parse_inline_table(sp + 1, doc, ml_section, ml_tidx, &ok);
				if (!ok) goto fail;
				ml_tidx++;
			}
			continue;
		}

		if (!*p || *p == '#') continue;

		/* [[array-of-tables]] */
		if (p[0] == '[' && p[1] == '[') {
			char *end = strstr(p + 2, "]]");
			if (!end || !rest_is_blank_or_comment(end + 2)) goto fail;
			int len = (int)(end - (p + 2));
			if (!is_valid_section(p + 2, len)) goto fail;
			strncpy(cur_section, p + 2, (size_t)len);
			cur_section[len] = '\0';
			cur_tidx = toml_table_count(doc, cur_section);
			continue;
		}

		/* [section] */
		if (p[0] == '[') {
			char *end = strchr(p + 1, ']');
			if (!end || !rest_is_blank_or_comment(end + 1)) goto fail;
			int len = (int)(end - (p + 1));
			if (!is_valid_section(p + 1, len)) goto fail;
			strncpy(cur_section, p + 1, (size_t)len);
			cur_section[len] = '\0';
			cur_tidx = -1;
			continue;
		}

		/* key = value */
		char *eq = strchr(p, '=');
		if (!eq) goto fail;

		int klen = (int)(eq - p);
		while (klen > 0 && isspace((unsigned char)p[klen - 1])) klen--;
		if (!is_valid_key(p, klen)) goto fail;
		char key[TOML_MAX_STR];
		strncpy(key, p, (size_t)klen);
		key[klen] = '\0';

		char *v = strtrim(eq + 1);
		strip_inline_comment(v);
		v = strtrim(v);
		if (!*v) goto fail;

		/* ── compact array-of-tables: key = [ or key = [{...},...] ── */
		if (*v == '[') {
			const char *after = v + 1;
			while (isspace((unsigned char)*after)) after++;

			if (*after == '\0') {
				/* multi-line array: opening '[' on its own */
				strncpy(ml_section, key, TOML_MAX_STR - 1);
				ml_section[TOML_MAX_STR - 1] = '\0';
				ml_tidx   = 0;
				ml_active = 1;
				continue;
			}

			if (*after == '{') {
				/* single-line array of inline tables: key = [{...}, ...] */
				const char *sp = after;
				int tidx_local = 0;
				while (*sp) {
					while (isspace((unsigned char)*sp) || *sp == ',') sp++;
					if (*sp == ']') {
						if (!rest_is_blank_or_comment(sp + 1)) goto fail;
						break;
					}
					if (*sp != '{') goto fail;
					int ok = 0;
					sp = parse_inline_table(sp + 1, doc, key, tidx_local++, &ok);
					if (!ok) goto fail;
				}
				if (*sp != ']') goto fail;
				continue;
			}
		}

		/* ── standard scalar / array value ── */
		if (doc->n >= TOML_MAX_ENTRIES) {
			fprintf(stderr, "dwm: toml_parse: exceeded TOML_MAX_ENTRIES (%d)\n",
			        TOML_MAX_ENTRIES);
			goto fail;
		}
		TomlEntry *ent = &doc->entries[doc->n];
		strncpy(ent->section, cur_section, TOML_MAX_STR - 1);
		ent->section[TOML_MAX_STR - 1] = '\0';
		ent->table_idx = cur_tidx;
		strncpy(ent->key, key, TOML_MAX_STR - 1);
		ent->key[TOML_MAX_STR - 1] = '\0';

		if (*v == '"') {
			ent->val.type = TOML_STRING;
			const char *sp = unescape_into(v + 1, ent->val.s, TOML_MAX_STR);
			if (*sp != '"' || !rest_is_blank_or_comment(sp + 1)) goto fail;
		} else if (*v == '[') {
			int arr_ok = 0;
			const char *sp = parse_string_array(v, &ent->val, &arr_ok);
			if (!arr_ok || !rest_is_blank_or_comment(sp)) goto fail;
		} else {
			if (!parse_scalar_unquoted(v, &ent->val)) goto fail;
		}
		doc->n++;
	}

	if (ml_active) goto fail;
	fclose(f);
	return 1;

fail:
	fclose(f);
	doc->n = 0;
	return 0;
}

const TomlValue *
toml_get(const TomlDoc *doc, const char *section, const char *key)
{
	int i;
	for (i = 0; i < doc->n; i++) {
		const TomlEntry *e = &doc->entries[i];
		if (e->table_idx < 0
		    && strcmp(e->section, section) == 0
		    && strcmp(e->key, key) == 0)
			return &e->val;
	}
	return NULL;
}

const TomlValue *
toml_table_get(const TomlDoc *doc, const char *section, int idx, const char *key)
{
	int i;
	for (i = 0; i < doc->n; i++) {
		const TomlEntry *e = &doc->entries[i];
		if (e->table_idx == idx
		    && strcmp(e->section, section) == 0
		    && strcmp(e->key, key) == 0)
			return &e->val;
	}
	return NULL;
}
