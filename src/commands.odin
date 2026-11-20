// command running functions

package catm

import "core:c/libc"
import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strconv"
import "core:strings"
import "core:time"
import dt "core:time/datetime"

Command :: enum {
	None,
	Help,
	Dump_Config,
	Generate_Config,
	List_Assignments,
	List_Courses,
	Query_Assignments,
	Query_Courses,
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
		canvas_api_url=raw_url,
		courses={},
		rec_window=7,
	}
	write_config_file(options, &new_config, allocator=allocator)
}

// ========================
// === List Assignments ===
// ========================

cmd_list_assignments :: proc(options: ^Options, allocator := context.allocator) {
	config := read_config_file(options, allocator)
	defer destroy_config(&config)

	asnmts := read_assignments_file(options, allocator)
	defer {
		for &i in asnmts {
			delete(i.name)
		}
		delete(asnmts)
	}
	if len(asnmts) == 0 {
		fmt.printf("* No Assigmnets\n")
		return
	}

	padding: [1]int = {0}
	course_id_map := make(map[int]string, allocator=allocator)
	defer delete(course_id_map)
	for i in config.courses {
		course_id_map[i.course_id] = i.name
		if len(i.name) > padding[0] {
			padding[0] = len(i.name)
		}
	}

	// list assignments, due date, and course NAME
	months := []string{
		"Jan", "Feb", "Mar", "Apr", "May", "Jun",
		"Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
	}
	weekdays := []string{
		"Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun",
	}
	colors := []string{
		"\x1b[32m", "\x1b[31m", "\x1b[33m", "\x1b[34m", "\x1b[35m",
	}
	color_idx: int = 0
	for i, idx in asnmts {
		// TODO: get weekday from date
		target_time, _ := time.components_to_time(i.date_due.year, i.date_due.month, i.date_due.day, 0, 0, 0, 0)
		target_weekday: time.Weekday = time.weekday(target_time)
		weekday := weekdays[target_weekday]
		month := months[i.date_due.month-1]
		if idx != 0 {
			prev_time, _ := time.components_to_time(
				asnmts[idx-1].date_due.year,
				asnmts[idx-1].date_due.month,
				asnmts[idx-1].date_due.day,
				0, 0, 0, 0,
			)
			if target_time != prev_time {
				color_idx = (color_idx + 1) % len(colors)
			}
		}
		fmt.printf(
			"%s[%s %02d.%s]%s %s\n",
			colors[color_idx],
			weekday,
			i.date_due.day,
			month,
			"\x1b[0m",
			i.name,
		)
	}
}

// ====================
// === List Courses ===
// ====================

cmd_list_courses :: proc(options: ^Options, allocator := context.allocator) {
	config := read_config_file(options, allocator)
	defer destroy_config(&config)
	
	fmt.printf("=== Courses ===\n")
	for i in config.courses {
		fmt.printf("* %s\n", i.name)
	}
}

// ==========================
// === Query Assignments ===
// ==========================

date_from_string :: proc(alpha: string) -> dt.Date {
	// "YYYY-MM-DD", month and day may be one digit
	year, month, day: int
	year, _ = strconv.parse_int(alpha[0:4])
	if alpha[6] == '-' {
		month, _ = strconv.parse_int(alpha[5:6])
		day, _ = strconv.parse_int(alpha[7:])
	} else {
		month, _ = strconv.parse_int(alpha[5:7])
		day, _ = strconv.parse_int(alpha[8:])
	}
	return dt.Date{year=cast(i64)year, month=cast(i8)month, day=cast(i8)day}
}

generate_plannables_url :: proc(days_forward: int, config: ^Config, allocator := context.allocator) -> string {
	builder: strings.Builder
	strings.builder_init(&builder, allocator=allocator)
	strings.write_string(&builder, config.canvas_api_url)
	strings.write_string(&builder, "/calendar_events?")
	switch len(config.courses) {
	case 1:
		tmp_buffer: [32]byte
		tmp_str := fmt.bprintf(tmp_buffer[:], "context_codes[]=course_%d", config.courses[0].course_id)
		strings.write_string(&builder, tmp_str)
	case:
		for idx in 0..<len(config.courses) {
			if idx == len(config.courses) - 1 {
				tmp_buffer: [32]byte
				tmp_str := fmt.bprintf(tmp_buffer[:], "context_codes[]=course_%d", config.courses[idx].course_id)
				strings.write_string(&builder, tmp_str)
			} else {
				tmp_buffer: [32]byte
				tmp_str := fmt.bprintf(tmp_buffer[:], "context_codes[]=course_%d&", config.courses[idx].course_id)
				strings.write_string(&builder, tmp_str)
			}
		}
	}
	curr_dt, _ := time.time_to_datetime(time.now())
	curr_date := curr_dt.date
	new_date, _ := dt.add_days_to_date(curr_date, cast(i64)days_forward)
	tmp_buffer: [256]byte
	tmp_str := fmt.bprintf(
		tmp_buffer[:],
		"&start_date=%04d-%02d-%02d&end_date=3000-01-01&type=assignment&excludes[]=description&excludes[]=child_events&excludes[]=assignment",
		new_date.year,
		new_date.month,
		new_date.day,
	)
	strings.write_string(&builder, tmp_str)
	return strings.to_string(builder)
}

query_calendar_events :: proc(days_forward: int, asnmts: ^[dynamic]Asnmt_Info, options: ^Options, config: ^Config, allocator := context.allocator) {
	curl_handle: Curl_Handle
	ch_init(&curl_handle, allocator)
	defer ch_delete(&curl_handle)
	ch_add_header(&curl_handle, "Authorization: Bearer %s", config.access_token)
	// generate parameters
	curr_dt, _ := time.time_to_datetime(time.now())
	curr_date := curr_dt.date
	new_date, _ := dt.add_days_to_date(curr_date, cast(i64)days_forward)
	for i in config.courses {
		ch_add_parameter(&curl_handle, "context_codes[]=course_%d", i.course_id)
	}
	ch_add_parameter(&curl_handle, "start_date=%04d-%02d-%02d", new_date.year, new_date.month, new_date.day)
	ch_add_parameter(&curl_handle, "end_date=3000-01-01")
	ch_add_parameter(&curl_handle, "type=assignment")
	ch_add_parameter(&curl_handle, "excludes[]=description")
	ch_add_parameter(&curl_handle, "excludes[]=child_events")
	ch_add_parameter(&curl_handle, "excludes[]=assignment")
	curl_handle.url = acprintf(
		"%s/calendar_events",
		config.canvas_api_url,
		allocator=allocator,
	)
	res := ch_perform(&curl_handle, options.verbose_mode)
	if res != .E_OK {
		print_error_msg("HTTPS request failed (code %d)\n", res)
		os.exit(1)
	}

	// 2. get assignment id's from assignment type plannables
	root, parse_err := json.parse(curl_handle.data[:], parse_integers=true, allocator=allocator)
	if parse_err != nil {
		print_error_msg("failed to parse response json\n")
		os.exit(1)
	}
	defer json.destroy_value(root)
	root_arr := root.(json.Array)
	for i in root_arr {
		plannable_obj := i.(json.Object)
		context_code := plannable_obj["context_code"].(string)
		name := plannable_obj["title"].(string)
		asnmt_id, _ := strconv.parse_int(plannable_obj["id"].(string)[10:])
		course_id, _ := strconv.parse_int(context_code[7:])
		new_asnmt: Asnmt_Info
		new_asnmt.course_id = course_id
		new_asnmt.asnmt_id = asnmt_id
		date_due := date_from_string(plannable_obj["all_day_date"].(string))
		new_asnmt.date_due = date_due

		// don't add duplicates for round 2
		if days_forward == 0 {
			new_asnmt.name = strings.clone(name, allocator=allocator)
			append(asnmts, new_asnmt)
			continue
		}
		was_found := false
		for j in asnmts[:] {
			if j.course_id == new_asnmt.course_id && j.asnmt_id == new_asnmt.asnmt_id {
				was_found = true
				break
			}
		}
		if !was_found {
			new_asnmt.name = strings.clone(name, allocator=allocator)
			append(asnmts, new_asnmt)
		}
	}
}

// request assignment information via assignment groups, and write into assignments.json
cmd_query_assignments :: proc(options: ^Options, allocator := context.allocator) {
	config := read_config_file(options, allocator)
	defer destroy_config(&config)

	if len(config.courses) == 0 {
		print_error_msg("no courses stored in config\n")
		os.exit(1)
	}

	asnmts := make([dynamic]Asnmt_Info, 0, 16, allocator=allocator)
	defer {
		for &i in asnmts {
			delete(i.name)
		}
		delete(asnmts)
	}

	// 1. get calendar events for today
	// 1.1. round 1: get calendar events starting today
	query_calendar_events(0, &asnmts, options, &config, allocator=allocator)
	// 1.2. round 2: get calendar events starting at latest event from rount 1
	// TODO: query for the date of the last assignment
	if len(asnmts) > 0 {
		last_asnmt := asnmts[len(asnmts)-1]
		curr_dt, _ := time.time_to_datetime(time.now())
		curr_date := curr_dt.date
		date_delta, _ := dt.subtract_dates(last_asnmt.date_due, curr_date)
		query_calendar_events(cast(int)date_delta.days, &asnmts, options, &config, allocator=allocator)
	}

	// 2. write to assignments.json
	write_assignments(asnmts[:], options, allocator=allocator)
}

// ======================
// === Query Courses ===
// ======================

filter_courses :: proc(courses: ^[dynamic]Course_Info, root_arr: ^json.Array, options: ^Options, config: ^Config, allocator := context.allocator) {
	curr_time := time.now()
	for i in root_arr^ {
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

		// store for a single write later
		course := Course_Info{
			name=strings.clone(course_obj["name"].(string), allocator=allocator),
			course_id=course_id,
		}
		append(courses, course)
	}
}

// request course information and write into config.json
cmd_query_courses :: proc(options: ^Options, allocator := context.allocator) {
	config := read_config_file(options, allocator)
	defer destroy_config(&config)

	// 1. prep request
	curl_handle: Curl_Handle
	ch_init(&curl_handle, allocator)
	defer ch_delete(&curl_handle)
	curl_handle.url = acprintf("%s/courses", config.canvas_api_url, allocator=allocator)
	ch_add_header(&curl_handle, "enrollment_status: active")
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
	courses := make([dynamic]Course_Info, 0, 8, allocator=allocator)
	defer {
		for &i in courses {
			delete(i.name)
		}
		delete(courses)
	}
	filter_courses(&courses, &root_arr, options, &config, allocator=allocator)

	new_config := Config{
		access_token=config.access_token,
		rec_window=config.rec_window,
		courses=courses[:],
		canvas_api_url=config.canvas_api_url,
	}
	write_config_file(options, &new_config, allocator=allocator)
}

