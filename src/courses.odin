// course and assignment representations
package catm

import "core:encoding/json"
import "core:fmt"
import "core:os"
import "core:strings"
import dt "core:time/datetime"

// basic course info
Course_Info :: struct {
	name: string `json:"name"`,
	course_id: int `json:"course_id"`,
}

// assignment info
Asnmt_Info :: struct {
	name: string `json:"name"`,
	course_id: int `json:"course_id"`,
	asnmt_id: int `json:"asnmt_id"`,
	date_due: dt.Date `json:"date_due"`,
}

read_assignments_file :: proc(options: ^Options, allocator := context.allocator) -> []Asnmt_Info {
	// 1. read assignments
	asnmt_path := fmt.aprintf("%s/assignments.json", options.catm_dir_path, allocator=allocator)
	defer delete(asnmt_path)
	asnmt_data, err_0 := os.read_entire_file(asnmt_path, allocator=allocator)
	if err_0 != nil {
		print_error_msg("failed to read assignments.json\n")
		os.exit(1)
	}
	defer delete(asnmt_data)

	// 2. parse assignments
	root, err_1 := json.parse(asnmt_data, parse_integers=true, allocator=allocator)
	if err_1 != nil {
		print_error_msg("failed to parse assignments.json\n")
		os.exit(1)
	}
	defer json.destroy_value(root)
	root_arr := root.(json.Array)
	asnmts := make([]Asnmt_Info, len(root_arr), allocator=allocator)
	for i, idx in root_arr {
		asnmt_obj := i.(json.Object)
		date_due := asnmt_obj["date_due"].(json.Object)
		curr_asnmt := Asnmt_Info{
			name=strings.clone(asnmt_obj["name"].(string)),
			course_id=cast(int)asnmt_obj["course_id"].(i64),
			asnmt_id=cast(int)asnmt_obj["asnmt_id"].(i64),
			date_due=dt.Date{
				year=date_due["year"].(i64),
				month=cast(i8)date_due["month"].(i64),
				day=cast(i8)date_due["day"].(i64),
			},
		}
		asnmts[idx] = curr_asnmt
	}
	return asnmts
}

write_assignments :: proc(asnmts: []Asnmt_Info, options: ^Options, allocator := context.allocator) {
	assignments_path := fmt.aprintf("%s/assignments.json", options.catm_dir_path, allocator=allocator)
	defer delete(assignments_path)
	assignments_data, err_0 := json.marshal(asnmts, opt={pretty=true, use_spaces=false}, allocator=allocator)
	if err_0 != nil {
		print_error_msg("failed to marshal assignments\n")
		os.exit(1)
	}
	defer delete(assignments_data)

	if options.verbose_mode {
		print_log_msg("new assignments: \n%s\n", assignments_data)
	}

	// 1. ask for confirmation
	response_buffer: [32]byte
	response := get_user_input("Write to $HOME/.config/catm/assignments.json? [y/N]: ", response_buffer[:], allocator)
	if !(response[0] == 'y' || response[0] == 'Y') {
		return
	}

	// 2. if yes, write to config file
	assignments_file, err_2 := os.open(assignments_path, {.Write, .Trunc, .Create})
	if err_2 != nil {
		print_error_msg("failed to open $HOME/.config/catm/assignments.json\n")
		os.exit(1)
	}
	defer os.close(assignments_file)
	bytes_written, err_3 := os.write(assignments_file, transmute([]u8)assignments_data)
	if err_3 != nil {
		print_error_msg("failed to write to $HOME/.config/catm/assignments.json\n")
		os.exit(1)
	}
	print_log_msg("successful write to $HOME/.config/catm/assignments.json\n")
}
