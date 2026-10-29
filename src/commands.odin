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

cmd_generate_config :: proc() {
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

