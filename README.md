# irori-nix

Nix packaging for the official [Irori](https://github.com/irori-app/irori) Linux release tarball.

Run it directly:

```bash
nix run github:davidvanderklay/irori-nix
```

Use it as a flake input:

```nix
irori = {
  url = "github:davidvanderklay/irori-nix";
  inputs.nixpkgs.follows = "nixpkgs";
};
```

The update workflow checks Irori releases every six hours, rewrites `sources.json`, runs `nix flake check`, and opens and auto-merges a pull request when a new release is out.

The package is adapted from upstream's own `flake.nix`, which is bumped by hand and often lags behind releases.
