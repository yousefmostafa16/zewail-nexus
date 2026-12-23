/**
 * Entry point for the static (GitHub Pages) build.
 *
 * `./shim/install` replaces window.fetch for /api/* with the in-browser data
 * layer, then the original application entry (`../src/main`) mounts unchanged.
 */
import "./shim/install";
import "../src/main";
