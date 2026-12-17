#include <pwd.h>
#include <security/pam_appl.h>
#include <stdio.h>
#include <unistd.h>

/* The supplied private service directory contains pam_faillock only. */
int main(int argc, char **argv) {
    const struct pam_conv conversation = {NULL, NULL};
    struct passwd *account = getpwuid(getuid());
    if (argc != 3 || !account || !getuid())
        return 2;
    pam_handle_t *handle = NULL;
    int result = pam_start_confdir(argv[2], account->pw_name, &conversation, argv[1], &handle);
    if (result != PAM_SUCCESS)
        return 2;
    result = pam_authenticate(handle, 0);
    pam_end(handle, result);
    if (result == PAM_SUCCESS)
        return 0;
    if (result == PAM_AUTH_ERR)
        return 1;
    if (result == PAM_PERM_DENIED)
        return 3;
    fprintf(stderr, "Unexpected tally result %d\n", result);
    return 2;
}
