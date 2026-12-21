/*
 * mixer.c — a C stand-in for the controller of a dough mixer.
 *
 * There is no hardware in this sample. This program plays the controller,
 * the motor and the emergency-stop button. Someone hits the emergency stop
 * because a hand or a sleeve is in the bowl; a moment later someone else
 * twists the button back out. If that restarts the machine, the button has
 * made things worse. So the controller itself stays stopped when the button
 * is released. It runs again only after a reset and then a start, each a
 * separate act; it refuses a reset while the button is still pressed, and
 * every refusal says which step is missing. "press" and "release" stand in
 * for the button. It reports every 0.3 s.
 *
 *   in:  start | stop | press | release | reset
 *   out: {"event":"emergency stop · motor stopped at once"}
 *        {"state":"estop_latched"}
 *
 * Build: cc -O2 -o mixer mixer.c
 */
#include <stdio.h>
#include <string.h>
#include <sys/select.h>

enum { STOPPED, RUNNING, HELD, LATCHED };
static const char *name[] = { "stopped", "running", "estop_held", "estop_latched" };

int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    /* Unbuffered: a second command already sent must stay visible to select(). */
    setvbuf(stdin, NULL, _IONBF, 0);
    int state = STOPPED;
    char line[32];
    for (;;) {
        fd_set fds;
        FD_ZERO(&fds);
        FD_SET(0, &fds);
        struct timeval tv = { 0, 300000 };
        if (select(1, &fds, NULL, NULL, &tv) > 0) {
            if (!fgets(line, sizeof line, stdin)) return 0;
            if (strncmp(line, "press", 5) == 0) {
                if (state == RUNNING) {
                    /* Stopped when the button goes in, not at the next report. */
                    printf("{\"event\":\"emergency stop · motor stopped at once\"}\n");
                } else if (state != HELD) {
                    printf("{\"event\":\"emergency stop pressed\"}\n");
                }
                state = HELD;
            } else if (strncmp(line, "release", 7) == 0) {
                if (state == HELD) {
                    state = LATCHED;
                    printf("{\"event\":\"button released · still stopped · a reset is needed before a start\"}\n");
                }
            } else if (strncmp(line, "reset", 5) == 0) {
                if (state == HELD) {
                    printf("{\"event\":\"refused: the emergency stop is still pressed · release it first\"}\n");
                } else if (state == LATCHED) {
                    state = STOPPED;
                    printf("{\"event\":\"reset · ready to start\"}\n");
                } else {
                    printf("{\"event\":\"nothing to reset\"}\n");
                }
            } else if (strncmp(line, "start", 5) == 0) {
                if (state == HELD) {
                    printf("{\"event\":\"refused: the emergency stop is pressed · release it, then reset\"}\n");
                } else if (state == LATCHED) {
                    printf("{\"event\":\"refused: reset first · releasing the button does not restart the mixer\"}\n");
                } else if (state == STOPPED) {
                    state = RUNNING;
                    printf("{\"event\":\"mixer started\"}\n");
                } else {
                    printf("{\"event\":\"already running\"}\n");
                }
            } else if (strncmp(line, "stop", 4) == 0) {
                if (state == RUNNING) {
                    state = STOPPED;
                    printf("{\"event\":\"mixer stopped\"}\n");
                }
            }
            continue;
        }
        printf("{\"state\":\"%s\"}\n", name[state]);
    }
}
