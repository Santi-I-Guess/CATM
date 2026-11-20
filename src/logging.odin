// logging and printing functions

package catm

import "core:fmt"

print_debug_msg :: proc(the_fmt: string, the_args: ..any) {
	fmt.eprintf("[\x1b[33mdebug\x1b[0m] ")
	fmt.eprintf(the_fmt, ..the_args)
}

print_error_msg :: proc(the_fmt: string, the_args: ..any) {
	fmt.eprintf("[\x1b[31merror\x1b[0m] ")
	fmt.eprintf(the_fmt, ..the_args)
}

print_log_msg :: proc(the_fmt: string, the_args: ..any) {
	fmt.eprintf("[\x1b[32mlog\x1b[0m] ")
	fmt.eprintf(the_fmt, ..the_args)
}

print_help :: proc() {
	fmt.eprintf("catm: the canvas assignment manager\n")
	fmt.eprintf("commands:\n")
	fmt.eprintf("    dump-config: print out config\n")
	fmt.eprintf("    generate-config: generate new config at $HOME/.config/catm/config.json\n")
	fmt.eprintf("    list-assignments: list stored assignments\n")
	fmt.eprintf("    list-courses: list stored courses\n")
	fmt.eprintf("    query-assignments: request assignments of stored courses\n")
	fmt.eprintf("    query-courses: request courses and associated assignment groups\n")
	fmt.eprintf("    help: print this help screen\n\n")
	fmt.eprintf("options:\n")
	fmt.eprintf("    -v, --verbose: print HTTPS request info and preview files before writing\n\n")
	fmt.eprintf("config fields:\n")
	fmt.eprintf("    access_token: canvas api token used for HTTPS requests\n")
	fmt.eprintf("    canvas_api_url: canvas API endpoint for your institution,\n")
	fmt.eprintf("                usually in the form subdom.domain.topdom/api/vX\n")
	fmt.eprintf("    courses: stores course info for query-assignments\n")
	fmt.eprintf("    rec_window: for list-assignments, only show assignments due within N days\n")
}
