#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "protocol.h"
static struct wl_seat *seat;
static struct ext_idle_notifier_v1 *notifier;
static void add(void *p, struct wl_registry *r, uint32_t id, const char *name, uint32_t v) {
    if (!strcmp(name,"wl_seat") && !seat)
        seat = wl_registry_bind(r,id,&wl_seat_interface,1);
    if (!strcmp(name,"ext_idle_notifier_v1"))
        notifier = wl_registry_bind(r,id,&ext_idle_notifier_v1_interface,v >= 2 ? 2 : 1);
}
static void removed(void *p, struct wl_registry *r, uint32_t id) {}
static void idle(void *p, struct ext_idle_notification_v1 *n) { puts("idle"); }
static void resume(void *p, struct ext_idle_notification_v1 *n) { puts("active"); }
int main(int argc, char **argv) {
    setbuf(stdout,NULL);
    struct wl_display *d = wl_display_connect(NULL);
    if (!d) return 1;
    struct wl_registry *r = wl_display_get_registry(d);
    const struct wl_registry_listener registry = {add,removed};
    wl_registry_add_listener(r,&registry,NULL);
    if (wl_display_roundtrip(d)<0 || !seat || !notifier) return 2;
    unsigned ms = argc==2 ? atoi(argv[1]) : 180000;
    struct ext_idle_notification_v1 *n = ext_idle_notifier_v1_get_version(notifier)>=2 ?
        ext_idle_notifier_v1_get_input_idle_notification(notifier,ms,seat) :
        ext_idle_notifier_v1_get_idle_notification(notifier,ms,seat);
    const struct ext_idle_notification_v1_listener listener = {idle,resume};
    ext_idle_notification_v1_add_listener(n,&listener,NULL);
    puts("active");
    while (wl_display_dispatch(d)>=0) {}
    return 3;
}
