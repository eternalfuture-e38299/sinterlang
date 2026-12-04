# std.fs (nested modules)

Implemented:
- `std.fs.metadata` — `stat` size/mode/uid/gid/mtime/inode/nlink, regular/dir/symlink tests, `chmod`, `chown`, `realpath`, `readlink`, symlink/hard-link creation, `statvfs` capacity.
- `std.fs.walk` — depth-first recursive traversal, file/all variants, text rendering, recursive removal. Symbolic links are not followed, so cycles cannot hang a walk.

Not implemented:
- Windows metadata and link operations return -1/false (`E_NOT_IMPLEMENTED`); `std.file` still provides basic file operations.
- ACLs, extended attributes, inotify/FSEvents and file-change journals are not exposed.
