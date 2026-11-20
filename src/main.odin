package catm

import "core:fmt"
import "core:mem"
import "core:os"

// catm process options
Options :: struct {
	command: Command,
	catm_dir_path: string,
	verbose_mode: bool,
}

get_options :: proc(args: []string, allocator := context.allocator) -> Options {
	home_var := os.get_env("HOME", allocator)
	if home_var == "" {
		print_error_msg("could not determine $HOME\n")
		os.exit(1)
	}
	catm_dir_path := fmt.aprintf("%s/.config/catm", home_var, allocator=allocator)
	delete(home_var)

	options: Options = {.None, catm_dir_path, false}
	for arg in args {
		curr_verbose_mode := false
		curr_cmd := Command.None

		if arg == "-v" || arg == "--verbose" {
			curr_verbose_mode = true
		} else if arg == "help" {
			curr_cmd = .Help
		} else if arg == "dump-config" {
			curr_cmd = .Dump_Config
		} else if arg == "generate-config" {
			curr_cmd = .Generate_Config
		} else if arg == "list-assignments" {
			curr_cmd = .List_Assignments
		} else if arg == "list-courses" {
			curr_cmd = .List_Courses
		} else if arg == "query-assignments" {
			curr_cmd = .Query_Assignments
		} else if arg == "query-courses" {
			curr_cmd = .Query_Courses
		} else {
			print_error_msg("unknown argument \"%s\"\n", arg)
			os.exit(1)
		}

		// quit on conflicting or excess args to avoid precedence guessing
		if curr_verbose_mode {
			if !options.verbose_mode {
				options.verbose_mode = true
			} else {
				print_error_msg("excess argument \"%s\"\n", arg)
				os.exit(1)
			}
		}
		if curr_cmd != .None {
			if options.command == .None {
				options.command = curr_cmd
			} else {
				print_error_msg("excess argument \"%s\"\n", arg)
				os.exit(1)
			}
		} 
	}
	return options
}

main :: proc() {
	when ODIN_DEBUG {
		track: mem.Tracking_Allocator
		mem.tracking_allocator_init(&track, context.allocator)
		context.allocator = mem.tracking_allocator(&track)

		defer {
			if len(track.allocation_map) > 0 {
				fmt.eprintf("=== %v allocations not freed: ===\n", len(track.allocation_map))
				for _, entry in track.allocation_map {
					fmt.eprintf("- %v bytes @ %v\n", entry.size, entry.location)
				}
			}
			mem.tracking_allocator_destroy(&track)
		}
	}

	if len(os.args) == 1 {
		print_error_msg("no arguments (use \"help\" for help)\n")
		os.exit(1)
	}

	options := get_options(os.args[1:])
	defer delete(options.catm_dir_path)

	switch options.command {
	case .None:
		print_error_msg("no command specified\n")
		os.exit(1)
	case .Help:
		print_help()
		os.exit(1)
	case .Dump_Config:
		cmd_dump_config(&options, context.allocator)
	case .Generate_Config:
		cmd_generate_config(&options, context.allocator)
	case .List_Assignments:
		cmd_list_assignments(&options, context.allocator)
	case .List_Courses:
		cmd_list_courses(&options, context.allocator)
	case .Query_Assignments:
		cmd_query_assignments(&options, context.allocator)
	case .Query_Courses:
		cmd_query_courses(&options, context.allocator)
	}
}
