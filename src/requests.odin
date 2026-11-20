// curl refactoring functionality

package catm

import "base:runtime"
import "core:fmt"
import "core:os"
import "core:strings"
import "vendor:curl"

// allocate cstring
acprintf :: proc(the_fmt: string, the_args: ..any, allocator := context.allocator) -> cstring {
	the_string := fmt.aprintf(the_fmt, ..the_args, allocator=allocator)
	the_string_c := strings.clone_to_cstring(the_string, allocator=allocator)
	delete(the_string)
	return the_string_c
}

// struct to help curl writeback
Write_Data :: struct {
	data: ^[dynamic]byte,
	ctx: ^runtime.Context,
}

// writeback for curl
writeback_proc :: proc "c" (ndata: rawptr, nsize: uint, nlength: uint, write_data: rawptr) -> uint {
	wdata := (^Write_Data)(write_data)
	nsize := nsize * nlength
	wsize := uint(len(wdata.data))
	context = wdata.ctx^
	if resize_dynamic_array(wdata.data, wsize + nsize) != nil {
		return 0
	}
	return uint(copy(wdata.data[wsize:], ([^]byte)(ndata)[:nsize]))
}

// struct to store curl request info for logging purposes and convinience
Curl_Handle :: struct {
	allocator: runtime.Allocator,
	hcurl: ^curl.CURL,
	url: cstring,
	headers: [dynamic]cstring,
	parameters: [dynamic]cstring,
	data: [dynamic]u8,
}

ch_init :: proc(curl_handle: ^Curl_Handle, allocator := context.allocator) {
	curl_handle.allocator = allocator
	curl_handle.hcurl = curl.easy_init()
	curl_handle.url = ""
	curl_handle.headers = make([dynamic]cstring, 0, 4, allocator=allocator)
	curl_handle.parameters = make([dynamic]cstring, 0, 4, allocator=allocator)
	curl_handle.data = make([dynamic]u8, 0, 16, allocator=allocator)
}

ch_delete :: proc(curl_handle: ^Curl_Handle) {
	for &i in curl_handle.headers {
		delete(i)
	}
	for &i in curl_handle.parameters {
		delete(i)
	}
	delete(curl_handle.headers)
	delete(curl_handle.parameters)
	delete(curl_handle.data)
	delete(curl_handle.url)
	curl.easy_cleanup(curl_handle.hcurl)
}

ch_add_header :: proc(curl_handle: ^Curl_Handle, the_fmt: string, the_args: ..any) {
	header := acprintf(the_fmt, ..the_args, allocator=curl_handle.allocator)
	append(&curl_handle.headers, header)
}

ch_add_parameter :: proc(curl_handle: ^Curl_Handle, the_fmt: string, the_args: ..any) {
	parameter := acprintf(the_fmt, ..the_args, allocator=curl_handle.allocator)
	append(&curl_handle.parameters, parameter)
}

_ch_construct_url :: proc(curl_handle: ^Curl_Handle) -> cstring {
	builder: strings.Builder
	strings.builder_init(&builder, allocator=curl_handle.allocator)
	strings.write_string(&builder, string(curl_handle.url))
	strings.write_byte(&builder, '?')
	for i, idx in curl_handle.parameters {
		strings.write_string(&builder, string(i))
		if idx < len(curl_handle.parameters) {
			strings.write_byte(&builder, '&')
		}
	}
	final_url := strings.clone_to_cstring(strings.to_string(builder))
	strings.builder_destroy(&builder)
	return final_url
}

ch_perform :: proc(curl_handle: ^Curl_Handle, verbose_mode: bool) -> curl.code {
	// https://forum.odin-lang.org/t/working-with-curl/1705
	ctx_clone, ctx_err := new_clone(context)
	if ctx_err != nil {
		print_error_msg("failed to clone context")
		os.exit(1)
	}
	defer free(ctx_clone)
	wdata := Write_Data{
		data=&curl_handle.data,
		ctx=ctx_clone,
	}
	chunk: ^curl.slist = nil
	for &i in curl_handle.headers[:] {
		chunk = curl.slist_append(chunk, i)
	}

	final_url := _ch_construct_url(curl_handle)
	defer delete(final_url)
	curl.easy_setopt(curl_handle.hcurl, .URL, final_url)
	curl.easy_setopt(curl_handle.hcurl, .USERAGENT, "curl/8.22.0")
	curl.easy_setopt(curl_handle.hcurl, .WRITEFUNCTION, writeback_proc)
	curl.easy_setopt(curl_handle.hcurl, .WRITEDATA, &wdata)
	curl.easy_setopt(curl_handle.hcurl, .HTTPHEADER, chunk)
	if verbose_mode {
		print_log_msg("[https] url: %s\n", curl_handle.url)
		for &i in curl_handle.headers {
			print_log_msg("[https] - header: %s\n", i)
		}
		for &i in curl_handle.parameters {
			print_log_msg("[https] - param: %s\n", i)
		}
	}
	res := curl.easy_perform(curl_handle.hcurl)
	return res
}
