// `?raw` should import the file's raw contents as a string (Vite behaviour),
// regardless of extension. Volt honours it for most extensions but ignores it
// for `.md`, which it classifies as a non-asset and tries to compile as JS.
import md from "./note.md?raw";

console.log(md);
