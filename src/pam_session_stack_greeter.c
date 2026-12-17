#define _GNU_SOURCE
#include <security/pam_appl.h>
#include <security/pam_ext.h>
#include <security/pam_modules.h>

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/stat.h>
#include <string.h>
#include <sys/prctl.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#define BIOMETRIC_HELPER \
    "/usr/local/lib/session-stack-greeter/authenticate-biometric"
#define FACE_SELECTOR "session-stack-greeter:face:v1"
#define FINGERPRINT_SELECTOR "session-stack-greeter:fingerprint:v1"

#define METHOD_POLICY "/usr/local/share/session-stack-greeter/current/auth-policy"

struct methods {
    int password, face, fingerprint;
};

/* The release pointer publishes this policy together with the UI inventory.
 * Unknown accounts may use only the global password route. */
static int load_methods(const char *user, struct methods *methods) {
    FILE *policy = fopen(METHOD_POLICY, "re");
    struct stat st;
    char *line = NULL;
    size_t size = 0;
    int result = PAM_AUTH_ERR;

    if (!policy)
        return PAM_AUTH_ERR;
    if (fstat(fileno(policy), &st) || !S_ISREG(st.st_mode) || st.st_size == 0 ||
            st.st_uid != 0 || (st.st_mode & 022))
        goto out;
    while (getline(&line, &size, policy) >= 0) {
        char *end = strchr(line, '\n');
        if (!end)
            goto out;
        *end = '\0';
        if (strcmp(line, "password") == 0) {
            methods->password = 1;
            continue;
        }

        char *account = strchr(line, ' ');
        if (!account)
            goto out;
        *account++ = '\0';
        if (!*account || strpbrk(account, " \t\r\v\f"))
            goto out;

        if (strcmp(line, "face") == 0)
            methods->face |= strcmp(account, user) == 0;
        else if (strcmp(line, "fingerprint") == 0)
            methods->fingerprint |= strcmp(account, user) == 0;
        else
            goto out;
    }
    if (feof(policy) && !ferror(policy))
        result = PAM_SUCCESS;
out:
    free(line);
    fclose(policy);
    return result;
}

static int run_biometric_helper(const char *selector, const char *user) {
    pid_t child = fork();
    int status;

    if (child < 0)
        return PAM_SYSTEM_ERR;
    if (child == 0) {
        pid_t parent = getppid();

        if (prctl(PR_SET_PDEATHSIG, SIGTERM) != 0 || getppid() != parent)
            _exit(1);
        execl(BIOMETRIC_HELPER, BIOMETRIC_HELPER, selector, user,
              (char *)NULL);
        _exit(1);
    }

    while (waitpid(child, &status, 0) < 0) {
        if (errno != EINTR)
            return PAM_SYSTEM_ERR;
    }
    if (WIFEXITED(status) && WEXITSTATUS(status) == 0)
        return PAM_SUCCESS;
    return PAM_IGNORE;
}

PAM_EXTERN int pam_sm_authenticate(pam_handle_t *handle, int flags,
                                   int argc, const char **argv) {
    const char *user = NULL;
    int result;

    (void)flags;
    (void)argc;
    (void)argv;

    result = pam_get_user(handle, &user, NULL);
    if (result != PAM_SUCCESS || user == NULL || *user == '\0')
        return PAM_USER_UNKNOWN;

    struct methods allowed = {0};
    if (load_methods(user, &allowed) != PAM_SUCCESS)
        return PAM_AUTH_ERR;

    for (;;) {
        char *selector = NULL;

        result = pam_prompt(handle, PAM_PROMPT_ECHO_OFF, &selector,
                            "Authentication method:");
        if (result != PAM_SUCCESS || selector == NULL)
            return PAM_CONV_ERR;

        int face = strcmp(selector, FACE_SELECTOR) == 0;
        int fingerprint = strcmp(selector, FINGERPRINT_SELECTOR) == 0;
        /* A fallback greeter can send a password at the method prompt. */
        explicit_bzero(selector, strlen(selector));
        free(selector);

        if (!face && !fingerprint)
            return allowed.password ? PAM_IGNORE : PAM_AUTH_ERR;
        if ((face && !allowed.face) || (fingerprint && !allowed.fingerprint))
            return PAM_AUTH_ERR;

        result = run_biometric_helper(face ? FACE_SELECTOR : FINGERPRINT_SELECTOR, user);
        if (result != PAM_IGNORE)
            return result;

        /* Retry within this conversation to avoid greetd cancel/create races. */
    }
}

PAM_EXTERN int pam_sm_setcred(pam_handle_t *handle, int flags,
                              int argc, const char **argv) {
    (void)handle;
    (void)flags;
    (void)argc;
    (void)argv;
    return PAM_SUCCESS;
}
