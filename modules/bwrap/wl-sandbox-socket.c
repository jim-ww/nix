/* Listens on a Wayland socket whose clients are marked as sandboxed by the
 * compositor. The socket stays valid for as long as this process runs. */
#include <stdio.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <wayland-client.h>

#include "security-context-v1-client-protocol.h"

static struct wp_security_context_manager_v1 *manager;

static void
global(void *data, struct wl_registry *registry, uint32_t name,
		const char *interface, uint32_t version)
{
	if (!strcmp(interface, wp_security_context_manager_v1_interface.name))
		manager = wl_registry_bind(registry, name,
				&wp_security_context_manager_v1_interface, 1);
}

static void
global_remove(void *data, struct wl_registry *registry, uint32_t name)
{
}

static const struct wl_registry_listener registry_listener = {
	.global = global,
	.global_remove = global_remove,
};

int
main(int argc, char *argv[])
{
	struct sockaddr_un addr = {.sun_family = AF_UNIX};
	struct wp_security_context_v1 *context;
	struct wl_display *display;
	int listen_fd, close_fds[2];

	if (argc != 2 || strlen(argv[1]) >= sizeof(addr.sun_path)) {
		fprintf(stderr, "usage: %s <socket path>\n", argv[0]);
		return 1;
	}
	strcpy(addr.sun_path, argv[1]);

	if (!(display = wl_display_connect(NULL))) {
		fprintf(stderr, "failed to connect to the compositor\n");
		return 1;
	}
	wl_registry_add_listener(wl_display_get_registry(display), &registry_listener, NULL);
	if (wl_display_roundtrip(display) < 0 || !manager) {
		fprintf(stderr, "compositor does not support security-context-v1\n");
		return 1;
	}

	if ((listen_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0)) < 0
			|| bind(listen_fd, (struct sockaddr *)&addr, sizeof(addr)) < 0
			|| listen(listen_fd, 128) < 0 || pipe(close_fds) < 0) {
		perror("failed to create socket");
		return 1;
	}

	context = wp_security_context_manager_v1_create_listener(manager, listen_fd, close_fds[0]);
	wp_security_context_v1_set_sandbox_engine(context, "bwrap");
	wp_security_context_v1_commit(context);
	if (wl_display_roundtrip(display) < 0) {
		fprintf(stderr, "failed to create security context\n");
		unlink(argv[1]);
		return 1;
	}
	close(listen_fd);
	close(close_fds[0]);

	while (wl_display_dispatch(display) >= 0)
		;
	return 0;
}
