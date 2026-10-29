package catm

import "core:os"
import "core:fmt"

Command :: enum {
	Help = 0,
	None = 1,
	Dump_Config = 2,
	Generate_Config = 3,
	List_Assignments = 4,
	List_Courses = 5,
	Update_Assignments = 6,
	Update_Courses = 7,
}

// ===================
// === Dump Config ===
// ===================

cmd_dump_config :: proc(options: ^Options, allocator := context.allocator) {
	config_path := fmt.aprintf("%s/config.json", options.catm_dir_path, allocator=allocator)
	defer delete(config_path)
	config_data, err := os.read_entire_file(config_path, allocator=allocator)
	if err != nil {
		print_error_msg("could not read \"config.json\"\n")
		os.exit(1)
	}
	defer delete(config_data)

	if options.verbose_mode {
		print_log_msg("config file at $HOME/.config/catm/config.json\n")
	}
	fmt.printf("%s", string(config_data))
}

// =======================
// === Generate Config ===
// =======================

cmd_generate_config :: proc(options: ^Options, allocator := context.allocator) {
	config_path := fmt.aprintf("%s/config.json", options.catm_dir_path, allocator=allocator)
	defer delete(config_path)

	// 1. get access token from user
	buffer: [256]byte
	fmt.eprintf("Enter access token: ")
	bytes_read, err_0 := os.read(os.stdin, buffer[:])
	if err_0 != nil {
		print_error_msg("failed to read user input\n")
		os.exit(1)
	} else if bytes_read < 2 {
		print_error_msg("invalid access token\n")
		os.exit(1)
	}
	if !os.is_tty(os.stdin) {
		// in case input is piped in, for some reason
		fmt.eprintf("\n")
	}
	access_token := ""
	if buffer[bytes_read-1] == '\n' {
		access_token = string(buffer[:bytes_read-1])
	} else {
		access_token = string(buffer[:bytes_read])
	}

	// 2. generate config file
	new_config := fmt.aprintf(
		"{{\n\t\"access-token\": \"%s\",\n\t\"rec_window\": 7\n}}",
		access_token,
		allocator=allocator,
	)
	defer delete(new_config)
	if options.verbose_mode {
		print_log_msg("new config: \n%s\n", new_config)
	}

	// 3. ask for confirmation
	fmt.eprintf("Write to $HOME/.config/catm/config.json? [y/N]: ")
	bytes_read, err_0 = os.read(os.stdin, buffer[:])
	if err_0 != nil {
		print_error_msg("failed to read user input\n")
		os.exit(1)
	}

	// 4. if yes, write to config file
	if !(buffer[0] == 'y' || buffer[0] == 'Y') {
		return
	}
	config_file, err_1 := os.open(config_path, {.Write, .Trunc})
	if err_1 != nil {
		print_error_msg("failed to open $HOME/.config/catm/config.json\n")
		os.exit(1)
	}
	defer os.close(config_file)
	bytes_written, err_2 := os.write(config_file, transmute([]u8)new_config)
	if err_2 != nil {
		print_error_msg("failed to write to $HOME/.config/catm/config.json\n")
		os.exit(1)
	}
	print_log_msg("successful write to $HOME/.config/catm/config.json\n")
}

// ========================
// === List Assignments ===
// ========================

cmd_list_assignments :: proc() {
}

// ====================
// === List Courses ===
// ====================

cmd_list_courses :: proc() {
}

// ==========================
// === Update Assignments ===
// ==========================

cmd_update_assignments :: proc() {
}

// ======================
// === Update Courses ===
// ======================

cmd_update_courses :: proc() {
}

