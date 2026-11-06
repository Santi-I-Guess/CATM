// command running functions

package catm

import "base:runtime"
import "core:encoding/json"
import "core:fmt"
import "core:c/libc"
import "core:os"
import "core:strings"
import "core:time"
import "vendor:curl"

Command :: enum {
	None,
	Help,
	Dump_Config,
	Generate_Config,
	List_Assignments,
	List_Courses,
	Update_Assignments,
	Update_Courses,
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

get_user_input :: proc(prompt: string, buffer: []byte, allocator := context.allocator) -> string {
	fmt.eprintf(prompt)
	bytes_read, read_err := os.read(os.stdin, buffer[:])
	if read_err != nil {
		print_error_msg("failed to read user input\n")
		os.exit(1)
	}
	if !os.is_tty(os.stdin) {
		// in case input is piped in, for some reason
		fmt.eprintf("\n")
	}
	output: string
	if buffer[bytes_read-1] == '\n' {
		output = string(buffer[:bytes_read-1])
	} else {
		output = string(buffer[:bytes_read])
	}
	return output
}

Api_Url_Error :: enum {
	GOOD,
	TOO_SHORT,
	MISSING_API_PATH,
	ENDS_WITH_SLASH,
}

// ensure the form subdom.domain.topdom/api/vN
validate_api_url :: proc(raw_url: string) -> Api_Url_Error {
	// quick check, not guarentee
	if len(raw_url) <= 9 {
		return .TOO_SHORT
	} else if raw_url[len(raw_url)-1] == '/' {
		return .ENDS_WITH_SLASH
	}
	conds := [2]bool{
		raw_url[len(raw_url)-7:len(raw_url)-1] == "/api/v",
		libc.isdigit(cast(i32)raw_url[len(raw_url)-1]) != 0,
	}
	if !(conds[0] && conds[1]) {
		return .MISSING_API_PATH
	}
	return .GOOD
}

cmd_generate_config :: proc(options: ^Options, allocator := context.allocator) {
	config_path := fmt.aprintf("%s/config.json", options.catm_dir_path, allocator=allocator)
	defer delete(config_path)

	// 1. get access token and url from user
	access_token_buffer: [128]byte
	access_token := get_user_input("Enter access token: ", access_token_buffer[:], allocator)
	raw_url_buffer: [128]byte
	raw_url := get_user_input("Enter your institution's canvas url: ", raw_url_buffer[:], allocator)
	switch validate_api_url(raw_url) {
	case .GOOD:
		break
	case .TOO_SHORT:
		print_error_msg("\"%s\" is too short\n", raw_url)
		os.exit(1)
	case .MISSING_API_PATH:
		print_error_msg("\"%s\" missing api path\n", raw_url)
		os.exit(1)
	case .ENDS_WITH_SLASH:
		print_error_msg("\"%s\" should not end with a slash (/)\n", raw_url)
		os.exit(1)
	}

	new_config := Config{
		access_token=access_token,
		canvas_url=raw_url,
		courses={},
		rec_window=7,
	}
	write_config_file(options, &new_config, allocator=allocator)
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

get_assignment_groups :: proc(course_id: int, options: ^Options, config: ^Config, allocator := context.allocator) -> []int {
	curl_handle: Curl_Handle
	ch_init(&curl_handle, allocator)
	defer ch_delete(&curl_handle)
	curl_handle.url = acprintf("%s/courses/%i/assignment_groups", config.canvas_url, course_id, allocator=allocator)
	ch_add_header(&curl_handle, "Authorization: Bearer %s", config.access_token)
	res := ch_perform(&curl_handle, options.verbose_mode)
	if res != .E_OK {
		print_error_msg("HTTPS request failed (code %d)\n", res)
		os.exit(1)
	}

	root, parse_err := json.parse(curl_handle.data[:], parse_integers=true, allocator=allocator)
	if parse_err != nil {
		print_error_msg("failed to parse response json\n")
		os.exit(1)
	}
	defer json.destroy_value(root)
	root_arr := root.(json.Array)
	assignment_groups := make([]int, len(root_arr), allocator=allocator)

	for i, idx in root_arr {
		ag_obj := i.(json.Object)
		assignment_groups[idx] = cast(int)ag_obj["id"].(i64)
	}

	return assignment_groups
}

// update courses and their associated assignment groups
cmd_update_courses :: proc(options: ^Options, allocator := context.allocator) {
	config := read_config_file(options, allocator)
	defer destroy_config(&config)

	// 1. prep request
	curl_handle: Curl_Handle
	ch_init(&curl_handle, allocator)
	defer ch_delete(&curl_handle)
	curl_handle.url = acprintf("%s/courses", config.canvas_url, allocator=allocator)
	ch_add_header(&curl_handle, "Authorization: Bearer %s", config.access_token)
	res := ch_perform(&curl_handle, options.verbose_mode)
	if res != .E_OK {
		print_error_msg("HTTPS request failed (code %d)\n", res)
		os.exit(1)
	}

	// 2. handle response data
	root, parse_err := json.parse(curl_handle.data[:], parse_integers=true, allocator=allocator)
	if parse_err != nil {
		print_error_msg("failed to parse response json\n")
		os.exit(1)
	}
	defer json.destroy_value(root)
	root_arr := root.(json.Array)
	curr_time := time.now()
	courses := make([dynamic]Course_Info, 0, 8, allocator=allocator)
	defer {
		for &i in courses {
			delete(i.name)
			delete(i.assignment_groups)
		}
		delete(courses)
	}
	for i in root_arr {
		course_obj := i.(json.Object)
		// filter non-active course objects and courses outside relevant time
		if !("name" in course_obj) {
			continue
		}
		start_at_str := course_obj["start_at"].(string)
		end_at_str := course_obj["end_at"].(string)
		start_time, _ := time.rfc3339_to_time_utc(start_at_str)
		end_time, _ := time.rfc3339_to_time_utc(end_at_str)
		if !(start_time._nsec <= curr_time._nsec && curr_time._nsec <= end_time._nsec) {
			continue
		}

		// get assignment groups for the course
		course_id := cast(int)course_obj["id"].(i64)
		assignment_groups := get_assignment_groups(course_id, options, &config, allocator=allocator)

		// store for a single write later
		course := Course_Info{
			name=strings.clone(course_obj["name"].(string), allocator=allocator),
			course_id=course_id,
			assignment_groups=assignment_groups,
		}
		append(&courses, course)
	}

	new_config := Config{
		access_token=config.access_token,
		rec_window=config.rec_window,
		courses=courses[:],
		canvas_url=config.canvas_url,
	}
	write_config_file(options, &new_config, allocator=allocator)
}

