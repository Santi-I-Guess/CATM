# CATM: Canvas Task Manager

I want to make a program that does the following:
1. Get assignments from canvas using REST API
2. Seperate by course and order by due date
3. Calculate the percent work needed to be done for each remaining assignment
4. Profit

## Building

To build, you need an Odin programming language compiler on your computer.
See https://odin-lang.org/docs/install/ for install instructions on your
operating system.

On mac and linux, to build the executable, run `./build.sh`. This produces `./catm`.

## Usage

```bash
catm command
```

CATM relies on ~/.config/catm/config.json and ~/.config/catm/assignments.json,
so make sure ~/.config/catm exists before using.
