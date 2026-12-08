#define _POSIX_C_SOURCE 200809L
#include <assert.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include "../tomlparser.h"

static TomlDoc doc;

static void
write_tmp(char *tmpl, const char *content)
{
	int fd = mkstemp(tmpl);
	assert(fd >= 0);
	FILE *f = fdopen(fd, "w");
	assert(f != NULL);
	fputs(content, f);
	fclose(f);
}

static void
test_repo_configs(void)
{
	const TomlValue *v;

	assert(toml_parse("config/hotkeys.toml", &doc) == 1);
	v = toml_get(&doc, "vars", "terminal");
	assert(v && v->type == TOML_STRING && strcmp(v->s, "dwm-terminal") == 0);
	assert(toml_table_count(&doc, "keys") > 30);
	assert(toml_table_count(&doc, "tag_keys") == 9);
	assert(toml_table_count(&doc, "buttons") == 6);

	assert(toml_parse("config/themes.toml", &doc) == 1);
	assert(doc.n >= 30);
	v = toml_get(&doc, "active", "theme");
	assert(v && v->type == TOML_STRING && strcmp(v->s, "nord") == 0);
	v = toml_get(&doc, "theme.nord", "polybar_urgent");
	assert(v && v->type == TOML_STRING && strcmp(v->s, "#bf616a") == 0);

	assert(toml_parse("config/window-rules.toml", &doc) == 1);
	assert(toml_table_count(&doc, "rules") >= 8);
}

static void
test_valid_constructs(void)
{
	char path[] = "/tmp/toml_valid_XXXXXX";
	write_tmp(path,
		"# comment\n"
		"[vars]\n"
		"esc = \"line1\\n\\t\\\"quoted\\\"\\\\end # not-a-comment\" # trailing\n"
		"arr = [\"a\", \"b\\\"c\", ]\n"
		"empty = []\n"
		"flag = true\n"
		"num = -42\n"
		"flt = 0.25\n"
		"\n"
		"items = [{ k=\"v\", n=1 }, { k=\"w\", arr=[\"x\", \"y\"] }]\n"
		"\n"
		"ml = [\n"
		"  { name=\"one\", ok=true },\n"
		"  { name=\"two\", f=-0.5 },\n"
		"]\n"
		"\n"
		"[[tbl]]\n"
		"a = 10\n"
		"[[tbl]]\n"
		"a = 20\n"
	);

	assert(toml_parse(path, &doc) == 1);
	unlink(path);

	const TomlValue *v = toml_get(&doc, "vars", "esc");
	assert(v && v->type == TOML_STRING);
	assert(strcmp(v->s, "line1\n\t\"quoted\"\\end # not-a-comment") == 0);

	v = toml_get(&doc, "vars", "arr");
	assert(v && v->type == TOML_ARRAY && v->a.len == 2);
	assert(strcmp(v->a.items[0], "a") == 0);
	assert(strcmp(v->a.items[1], "b\"c") == 0);

	v = toml_get(&doc, "vars", "empty");
	assert(v && v->type == TOML_ARRAY && v->a.len == 0);

	v = toml_get(&doc, "vars", "num");
	assert(v && v->type == TOML_INT && v->i == -42);

	v = toml_get(&doc, "vars", "flt");
	assert(v && v->type == TOML_FLOAT && v->d > 0.24 && v->d < 0.26);

	assert(toml_table_count(&doc, "items") == 2);
	v = toml_table_get(&doc, "items", 1, "arr");
	assert(v && v->type == TOML_ARRAY && v->a.len == 2);

	assert(toml_table_count(&doc, "ml") == 2);
	v = toml_table_get(&doc, "ml", 1, "name");
	assert(v && v->type == TOML_STRING && strcmp(v->s, "two") == 0);

	assert(toml_table_count(&doc, "tbl") == 2);
	v = toml_table_get(&doc, "tbl", 1, "a");
	assert(v && v->type == TOML_INT && v->i == 20);
}

static void
test_malformed_inputs(void)
{
	const char *bad_cases[] = {
		"[[invalid\n",
		"[[invalid\nthis is not valid toml ===\n",
		"[unclosed\nkey = \"val\"\n",
		"[]\nkey = \"val\"\n",
		"just some garbage\n",
		"bad key = 1\n",
		"key = \n",
		"key = \"unterminated\n",
		"key = \"ok\" trailing\n",
		"key = [\"unclosed\"\n",
		"key = [\"a\" \"b\"]\n",
		"key = [\n  { a = 1 }\n",
		"key = [\n  not_a_table\n]\n",
		"key = [{ a = 1 b = 2 }]\n",
		"key = [{ a = \"unclosed }]\n",
		"key = bogus_unquoted\n",
	};

	for (size_t i = 0; i < sizeof(bad_cases) / sizeof(bad_cases[0]); i++) {
		char path[] = "/tmp/toml_bad_XXXXXX";
		write_tmp(path, bad_cases[i]);
		int rc = toml_parse(path, &doc);
		unlink(path);
		if (rc != 0) {
			fprintf(stderr, "FAIL: malformed case %zu unexpectedly parsed:\n%s\n",
			        i, bad_cases[i]);
			abort();
		}
		assert(doc.n == 0);
	}
}

static void
test_entry_limit(void)
{
	/* Verify files between legacy 512 cap and TOML_MAX_ENTRIES (1024) parse */
	char path_ok[] = "/tmp/toml_600_XXXXXX";
	int fd_ok = mkstemp(path_ok);
	assert(fd_ok >= 0);
	FILE *f_ok = fdopen(fd_ok, "w");
	assert(f_ok != NULL);
	fputs("[bulk]\n", f_ok);
	for (int i = 0; i < 600; i++)
		fprintf(f_ok, "k%d = %d\n", i, i);
	fclose(f_ok);
	assert(toml_parse(path_ok, &doc) == 1);
	assert(doc.n == 600);
	unlink(path_ok);

	char path[] = "/tmp/toml_limit_XXXXXX";
	int fd = mkstemp(path);
	assert(fd >= 0);
	FILE *f = fdopen(fd, "w");
	assert(f != NULL);
	fputs("[bulk]\n", f);
	for (int i = 0; i < TOML_MAX_ENTRIES + 5; i++)
		fprintf(f, "k%d = %d\n", i, i);
	fclose(f);

	int rc = toml_parse(path, &doc);
	unlink(path);
	assert(rc == 0);
	assert(doc.n == 0);
}

int
main(void)
{
	test_repo_configs();
	test_valid_constructs();
	test_malformed_inputs();
	test_entry_limit();
	printf("All tomlparser unit tests passed.\n");
	return 0;
}
