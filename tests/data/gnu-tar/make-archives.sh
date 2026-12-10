#!/bin/sh
# Make the golden archives with GNU tar, in a fresh tree.
set -eu
out="$1"
work=$(mktemp -d)
cd "$work"
mkdir -p tree/sub/deeper
printf 'hello, tar\n' > tree/hello.txt
: > tree/empty
printf '#!/bin/sh\necho run\n' > tree/run.sh
chmod 755 tree/run.sh
chmod 644 tree/hello.txt tree/empty
head -c 70000 /dev/zero | tr '\0' 'z' > tree/sub/big.bin
printf 'caf\303\251\n' > "tree/sub/$(printf 'caf\303\251.txt')"
long=tree/sub/deeper/aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa/bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb/cccccccccccccccccccccccccccccccccccccccccccccccccc/dddddddddddddddddddddddddddddddddddddddddddddddddd/eeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeeee
mkdir -p "$long"
printf 'deep\n' > "$long/a-file-with-a-rather-long-name-that-does-not-fit-the-ustar-name-field-on-its-own-0123456789.txt"
ln -s ../hello.txt tree/sub/link-to-hello
ln tree/hello.txt tree/sub/hard-hello
find tree -type d -exec chmod 755 {} +
common="--sort=name --mtime=@1700000000 --owner=0 --group=0 --numeric-owner"
tar $common --format=gnu -cf "$out/gnu.tar" tree
tar $common --format=posix --pax-option=delete=atime,delete=ctime -cf "$out/pax.tar" tree
tar $common --format=oldgnu -cf "$out/oldgnu.tar" tree
# ustar and v7 cannot hold the long path: a short tree.
mkdir short
cp -p tree/hello.txt short/
mkdir short/dir
printf 'in a directory\n' > short/dir/file.txt
chmod 644 short/dir/file.txt
chmod 755 short/dir
tar $common --format=ustar -cf "$out/ustar.tar" short
tar $common --format=v7 -cf "$out/v7.tar" short
# A sparse file, which extraction refuses.
truncate -s 1M sparse.img
printf 'x' | dd of=sparse.img bs=1 seek=524288 conv=notrunc 2>/dev/null
tar $common --format=gnu --sparse -cf "$out/sparse-gnu.tar" sparse.img
tar $common --format=posix --pax-option=delete=atime,delete=ctime --sparse -cf "$out/sparse-pax.tar" sparse.img
# A large uid and a negative time, in base-256.
printf 'x' > owned
tar --format=gnu --owner=4000000000 --group=0 --numeric-owner --mtime=@-100000 -cf "$out/base256.tar" owned
cd /
rm -rf "$work"
ls -l "$out"
