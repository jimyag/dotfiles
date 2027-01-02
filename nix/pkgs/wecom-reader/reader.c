#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <pwd.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <unistd.h>

static int valid_profile_name(const char *name) {
    size_t n = strlen(name);
    return n >= 1 && n <= 64 &&
           strspn(name, "0123456789abcdefABCDEF") == n;
}

static int emit_base64(FILE *out, const unsigned char *data, size_t length) {
    static const char table[] =
        "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    for (size_t i = 0; i < length; i += 3) {
        uint32_t value = (uint32_t)data[i] << 16;
        size_t remaining = length - i;
        if (remaining > 1) value |= (uint32_t)data[i + 1] << 8;
        if (remaining > 2) value |= (uint32_t)data[i + 2];
        fputc(table[(value >> 18) & 63], out);
        fputc(table[(value >> 12) & 63], out);
        fputc(remaining > 1 ? table[(value >> 6) & 63] : '=', out);
        fputc(remaining > 2 ? table[value & 63] : '=', out);
    }
    return ferror(out) ? 1 : 0;
}

static int emit_snapshot(int profiles, const char *profile) {
    int dir = openat(profiles, profile, O_RDONLY | O_DIRECTORY | O_NOFOLLOW);
    if (dir == -1) {
        perror(profile);
        return 1;
    }
    int fd = openat(dir, "conv_snapshot", O_RDONLY | O_NOFOLLOW | O_NONBLOCK);
    close(dir);
    if (fd == -1) {
        perror("conv_snapshot");
        return 1;
    }
    struct stat st;
    int result = 1;
    if (fstat(fd, &st) == -1) {
        perror("conv_snapshot");
    } else if (!S_ISREG(st.st_mode) || st.st_uid != getuid() || st.st_nlink != 1 ||
               st.st_size <= 0 || st.st_size > 64 * 1024 * 1024) {
        fprintf(stderr, "conv_snapshot: unexpected file type, owner, link count or size\n");
    } else {
        size_t length = (size_t)st.st_size;
        unsigned char *data = malloc(length);
        if (!data) {
            fprintf(stderr, "conv_snapshot: out of memory\n");
        } else {
            size_t used = 0;
            while (used < length) {
                ssize_t n = read(fd, data + used, length - used);
                if (n <= 0) break;
                used += (size_t)n;
            }
            if (used != length) {
                fprintf(stderr, "conv_snapshot: short read\n");
            } else if (printf("{\"profile\":\"%s\",\"data\":\"", profile) < 0 ||
                       emit_base64(stdout, data, length) ||
                       printf("\"}\n") < 0) {
                perror("stdout");
            } else {
                result = 0;
            }
            free(data);
        }
    }
    close(fd);
    return result;
}

static int snapshot_mode(void) {
    struct passwd *user = getpwuid(getuid());
    char path[PATH_MAX];
    if (!user || !user->pw_dir || user->pw_dir[0] != '/') return 1;
    int n = snprintf(path, sizeof path, "%s/Library/Containers/com.tencent.WeWorkMac/"
        "Data/Documents/Profiles", user->pw_dir);
    if (n < 0 || (size_t)n >= sizeof path) return 1;
    int root = open(path, O_RDONLY | O_DIRECTORY | O_NOFOLLOW_ANY);
    if (root == -1) {
        perror("WeCom profiles directory");
        return 1;
    }
    DIR *profiles = fdopendir(root);
    if (!profiles) {
        perror("WeCom profiles directory");
        close(root);
        return 1;
    }
    int failed = 0;
    struct dirent *entry;
    while ((entry = readdir(profiles)) != NULL) {
        if (!valid_profile_name(entry->d_name)) continue;
        failed |= emit_snapshot(root, entry->d_name);
    }
    closedir(profiles);
    if (printf("{\"complete\":true}\n") < 0) return 1;
    return failed;
}

int main(int argc, char **argv) {
    if (argc != 2 || strcmp(argv[1], "snapshot") != 0) {
        fprintf(stderr, "Expected snapshot\n");
        return 2;
    }
    return snapshot_mode();
}
