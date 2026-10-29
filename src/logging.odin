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
	fmt.eprintf("catm: the canvas assignment manager\n\n")
	fmt.eprintf("commands:\n")
	fmt.eprintf("    dump-config: print out config\n")
	fmt.eprintf("    generate-config: generate new config at ~/.config/catm/config.json\n")
	fmt.eprintf("    list-assignments: list stored assignments\n")
	fmt.eprintf("    list-courses: list stored courses\n")
	fmt.eprintf("    update-assignments: make HTTPS request for assignments of stored courses\n")
	fmt.eprintf("    update-courses: make HTTPS request for courses\n")
	fmt.eprintf("    help: print this help screen\n")
	fmt.eprintf("options:\n")
	fmt.eprintf("    -v, --verbose: print HTTPS request info and preview files before writing\n")
}
