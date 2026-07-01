// `dirlib/sub` is a subpath whose target is a *directory* that contains only a
// package.json ("main"/"module" fields, no index.js). Node, esbuild, and Vite
// all follow that package.json to the real file. Volt does not.
import { SUB } from "dirlib/sub";

console.log(SUB);
