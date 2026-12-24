
#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.11"
# dependencies = [
#   "windows-curses; sys_platform == 'win32'",
# ]
# ///
"""Пульт цифровых часов с будильником."""

import argparse
import curses
import os
import sys
import time
import subprocess

SEG_ORDER = "abcdefg"


def play_alarm_sound():
    """Воспроизводит системный звук Windows."""
    try:
        subprocess.Popen(
            [
                "powershell.exe",
                "-NoProfile",
                "-Command",
                "[System.Media.SystemSounds]::Asterisk.Play()"
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL
        )
    except OSError as exc:
        print("Audio error:", exc, file=sys.stderr)


def glyph(mask):
    lit = {name: bool(mask & (1 << i)) for i, name in enumerate(SEG_ORDER)}
    a, b, c, d = (lit[x] for x in ("a", "b", "c", "d"))
    e, f, g = (lit[x] for x in ("e", "f", "g"))
    return [
        " " + ("---" if a else "   ") + " ",
        ("|" if f else " ") + "   " + ("|" if b else " "),
        " " + ("---" if g else "   ") + " ",
        ("|" if e else " ") + "   " + ("|" if c else " "),
        " " + ("---" if d else "   ") + " ",
    ]


def draw(stdscr, masks, alarm, enabled, buzzer, auto, period, help_on):
    height, width = stdscr.getmaxyx()

    def put(y, x, text):
        if 0 <= y < height and x < width:
            try:
                stdscr.addnstr(y, x, text, width - x - 1)
            except curses.error:
                pass

    stdscr.clear()
    put(0, 1, "BCD CLOCK + ALARM")

    digits = [glyph(m) for m in masks]
    for row in range(5):
        line = ""
        for i in range(6):
            if i in (2, 4):
                line += (":" if row in (1, 3) else " ") + " "
            line += digits[i][row] + " "
        put(2 + row, 2, line)

    alarm_text = "%02d:%02d" % (
        alarm[0] * 10 + alarm[1],
        alarm[2] * 10 + alarm[3]
    )
    status = "ON" if enabled else "OFF"
    sound = "ACTIVE" if buzzer else "OFF"

    put(8, 2, "ALARM: %s    STATUS: %s    BUZZER: %s" %
        (alarm_text, status, sound))

    state = "Auto tick: %s | Period: %.2fs" % (
        "ON" if auto else "OFF", period)
    put(10, 1, state)
    put(11, 1, "q quit | r reset | h hour+ | m min+ | p auto | SPACE step")
    put(12, 1, "i alarm hour+ | n alarm minute+ | a enable/disable")

    if help_on:
        put(14, 1, "Protocol: S <6 hex masks>; A <h10> <h1> <m10> <m1> <enabled> <buzzer>")

    stdscr.refresh()


def run(stdscr, args):
    stdscr.nodelay(True)
    stdscr.timeout(0)

    try:
        curses.curs_set(0)
    except curses.error:
        pass

    cmd_fd = os.open(args.cmd, os.O_WRONLY)
    disp_fd = os.open(args.disp, os.O_RDWR | os.O_NONBLOCK)

    def send(command):
        os.write(cmd_fd, (command + "\n").encode("ascii"))

    masks = [0] * 6
    alarm = [0, 0, 0, 0]
    enabled = 0
    buzzer = 0
    last_buzzer = 0

    buffer = ""
    auto = not args.no_auto
    period = args.period
    next_tick = time.monotonic() + period
    help_on = False
    dirty = True

    send("R")

    try:
        while True:
            now = time.monotonic()

            if auto and now >= next_tick:
                send("T")
                next_tick = now + period

            ch = stdscr.getch()

            if ch != -1:
                key = chr(ch).lower() if ch < 256 else ""

                if key == "q":
                    send("Q")
                    break
                elif key == "r":
                    send("R")
                elif key == "h":
                    send("H")
                elif key == "m":
                    send("M")
                elif key == "i":
                    send("I")
                elif key == "n":
                    send("N")
                elif key == "a":
                    send("A")
                elif key == "p":
                    auto = not auto
                    next_tick = now + period
                    dirty = True
                elif ch == ord(" "):
                    send("T")
                elif key == "?":
                    help_on = not help_on
                    dirty = True

            try:
                data = os.read(disp_fd, 65536)
            except BlockingIOError:
                data = b""

            if data:
                buffer += data.decode("ascii", "replace")

                while "\n" in buffer:
                    line, buffer = buffer.split("\n", 1)
                    parts = line.split()

                    if len(parts) >= 7 and parts[0] == "S":
                        try:
                            frame = [int(x, 16) for x in parts[1:7]]
                        except ValueError:
                            continue

                        masks = frame
                        dirty = True

                    elif len(parts) >= 7 and parts[0] == "A":
                        try:
                            alarm = [int(x) for x in parts[1:5]]
                            enabled = int(parts[5])
                            buzzer = int(parts[6])
                        except ValueError:
                            continue

                        if buzzer and not last_buzzer:
                            play_alarm_sound()

                        last_buzzer = buzzer
                        dirty = True

            if dirty:
                draw(
                    stdscr, masks, alarm, enabled, buzzer,
                    auto, period, help_on
                )
                dirty = False

            time.sleep(0.02)

    finally:
        os.close(cmd_fd)
        os.close(disp_fd)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--cmd", default="cmd.fifo")
    parser.add_argument("--disp", default="disp.fifo")
    parser.add_argument("--period", type=float, default=1.0)
    parser.add_argument("--no-auto", action="store_true")
    args = parser.parse_args()

    try:
        curses.wrapper(lambda stdscr: run(stdscr, args))
    except FileNotFoundError as exc:
        print("panel: FIFO introuvable (%s)." % exc, file=sys.stderr)
        sys.exit(1)
    except BrokenPipeError:
        print("panel: simulateur déconnecté.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
