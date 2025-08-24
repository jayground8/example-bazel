load("@aspect_bazel_lib//lib:tar.bzl", "tar")
load("@rules_distroless//distroless:defs.bzl", "cacerts", "group", "home", "locale", "os_release", "passwd")
load("@rules_oci//oci:defs.bzl", "oci_image", "oci_image_index")
load(":variables.bzl", "MTIME", "NOBODY", "NONROOT", "ROOT", "USER_VARIANTS")

def base_image():
    tar(
        name = "rootfs",
        srcs = [],
        args = [
            "--format",
            "gnutar",
        ],
        compress = "gzip",
        mtree = ["./ type=dir uid=0 gid=0 time=0.0"],
    )

    tar(
        name = "tmp",
        srcs = [],
        # original tmp.tar was created on a gnutar, mimic that.
        args = [
            "--format",
            "gnutar",
        ],
        compress = "gzip",
        mtree = ["./tmp gname=root uname=root time=1501783453.0 mode=1777 gid=0 uid=0 type=dir"],
    )

    os_release(
        name = "os_release_debian13",
        content = {
            "PRETTY_NAME": "Distroless",
            "NAME": "Debian GNU/Linux",
            "ID": "debian",
            "VERSION_ID": "13",
            "VERSION": "Debian GNU/Linux 13 (trixie)",
        },
        time = MTIME,
    )

    locale(
        name = "locale_debian13_arm64",
        charset = "C.utf8",
        package = "@trixie//libc-bin/arm64:data",
        time = MTIME,
    )

    cacerts(
        name = "cacerts_debian13_arm64",
        package = "@trixie//ca-certificates/arm64:data",
        time = MTIME,
    )

    group(
        name = "group",
        entries = [
            {
                "name": "root",  # root_group
                "gid": ROOT,
                "password": "x",
            },
            {
                "name": "nobody",  # nobody_group
                "gid": NOBODY,
                "password": "x",
            },
            {
                "name": "tty",  # tty_group
                "gid": 5,
                "password": "x",
            },
            {
                "name": "staff",  # staff_group
                "gid": 50,
                "password": "x",
            },
            {
                "name": "nonroot",  # nonroot_group
                "gid": NONROOT,
                "password": "x",
            },
        ],
        time = MTIME,
    )

    passwd(
        name = "passwd",
        entries = [
            {
                "gecos": ["root"],
                "gid": ROOT,
                "shell": "/sbin/nologin",
                "home": "/root",
                "uid": ROOT,
                "password": "x",
                "username": "root",
            },
            {
                "gecos": ["nobody"],
                "gid": NOBODY,
                "home": "/nonexistent",
                "shell": "/sbin/nologin",
                "uid": NOBODY,
                "password": "x",
                "username": "nobody",
            },
            {
                "gecos": ["nonroot"],
                "gid": NONROOT,
                "home": "/home/nonroot",
                "shell": "/sbin/nologin",
                "uid": NONROOT,
                "password": "x",
                "username": "nonroot",
            },
        ],
    )

    home(
        name = "home",
        dirs = [
            {
                "home": "/root",
                "uid": ROOT,
                "gid": ROOT,
                "mode": 700,
            },
            {
                "home": "/home",
                "uid": ROOT,
                "gid": ROOT,
                "mode": 755,
            },
            {
                "home": "/home/nonroot",
                "uid": NONROOT,
                "gid": NONROOT,
                "mode": 700,
            },
        ],
    )

    for (user, _, _) in USER_VARIANTS:
        oci_image_index(
            name = "static_" + user + "_" + "debian13",
            images = [
                "static_" + user + "_" + "arm64" + "_" + "debian13",
            ],
        )

    for (user, uid, workdir) in USER_VARIANTS:
        oci_image(
            name = "static_" + user + "_" + "arm64" + "_" + "debian13",
            env = {
                "PATH": "/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin",
                # allows openssl to find the certificates by default
                # TODO: We should run update-ca-certifaces, but that requires "openssl rehash"
                # which would probably need to be run inside the container
                "SSL_CERT_FILE": "/etc/ssl/certs/ca-certificates.crt",
            },
            tars = [
                "@trixie//base-files/arm64",
                "@trixie//netbase/arm64",
                "@trixie//tzdata/arm64",
                "@trixie//media-types/arm64",
                "//:rootfs",
                "//:passwd",
                "//:home",
                "//:group",
                # Create /tmp, too many things assume it exists.
                # tmp.tar has a /tmp with the correct permissions 01777
                "//:tmp",
                ":nsswitch.tar",
                "//:os_release_" + "debian13",
                "//:cacerts_" + "debian13" + "_" + "arm64",
            ],
            user = "%d" % uid,
            workdir = workdir,
            os = "linux",
            architecture = "arm64",
        )
