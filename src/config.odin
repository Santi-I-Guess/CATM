// reading, handling, and writing functions for config.json

package catm

import "core:encoding/json"
import "core:fmt"
import "core:os"

// basic course info
Course_Info :: struct {
	name: string `json:"name"`,
	course_id: int `json:"course_id"`,
	assignment_groups: []int `json:"assignment_groups"`,
}

// representation of config.json
Config :: struct {
	access_token: string `json:"access_token"`,
	rec_window: int `json:"rec_window"`,
	canvas_url: string `json:"canvas_url"`,
	courses: []Course_Info `json:"courses"`,
}

destroy_config :: proc(config: ^Config) { delete(config.access_token)
	for &i in config.courses {
		delete(i.name)
		delete(i.assignment_groups)
	}
	delete(config.courses)
	delete(config.canvas_url)
}

read_config_file :: proc(options: ^Options, allocator := context.allocator) -> Config {
	// 1. read config
	config_path := fmt.aprintf("%s/config.json", options.catm_dir_path, allocator=allocator)
	defer delete(config_path)
	config_data, err_0 := os.read_entire_file(config_path, allocator=allocator)
	if err_0 != nil {
		print_error_msg("failed to read config.json\n")
		os.exit(1)
	}
	defer delete(config_data)

	// 2. parse config
	config := Config{}
	err_1 := json.unmarshal(config_data, &config, allocator=allocator)
	if err_1 != nil {
		print_error_msg("failed to unmarshal config.json\n")
		os.exit(1)
	}

	return config
}

write_config_file :: proc(options: ^Options, config: ^Config, allocator := context.allocator) {
	config_path := fmt.aprintf("%s/config.json", options.catm_dir_path, allocator=allocator)
	defer delete(config_path)
	config_data, err_0 := json.marshal(config^, opt={pretty=true, use_spaces=false}, allocator=allocator)
	if err_0 != nil {
		print_error_msg("failed to marshal config\n")
		os.exit(1)
	}
	defer delete(config_data)

	if options.verbose_mode {
		print_log_msg("new config: \n%s\n", config_data)
	}

	// 1. ask for confirmation
	fmt.eprintf("Write to $HOME/.config/catm/config.json? [y/N]: ")
	response_buffer: [32]byte
	response := get_user_input("Write to $HOME/.config/catm/config.json? [y/N]: ", response_buffer[:], allocator)
	if !(response[0] == 'y' || response[0] == 'Y') {
		return
	}

	// 2. if yes, write to config file
	config_file, err_2 := os.open(config_path, {.Write, .Trunc})
	if err_2 != nil {
		print_error_msg("failed to open $HOME/.config/catm/config.json\n")
		os.exit(1)
	}
	defer os.close(config_file)
	bytes_written, err_3 := os.write(config_file, transmute([]u8)config_data)
	if err_3 != nil {
		print_error_msg("failed to write to $HOME/.config/catm/config.json\n")
		os.exit(1)
	}
	print_log_msg("successful write to $HOME/.config/catm/config.json\n")
}
