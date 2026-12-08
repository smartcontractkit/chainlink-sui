{
  stdenv,
  pkgs,
  lib,
}: let
  # Pin golangci-lint explicitly instead of taking whatever the locked nixpkgs ships.
  # To bump: set version, replace both hashes with lib.fakeHash, run `nix develop`, and copy the
  # "got:" hashes from the errors (src first, then vendorHash).
  golangci-lint = pkgs.golangci-lint.overrideAttrs (finalAttrs: _: {
    version = "2.15.0";
    src = pkgs.fetchFromGitHub {
      owner = "golangci";
      repo = "golangci-lint";
      tag = "v${finalAttrs.version}";
      hash = "sha256-m9PoJHescRuT9DiKsb6LL+lQlc7RKAWDiRyf8pNMffA=";
    };
    vendorHash = "sha256-gWbhZc/BJwuiwyTMaR1ShEBI1lo0bGLCXsdj5n91baw=";
  });
in
(pkgs.pkgs.mkShell {
  buildInputs = with pkgs;
    [
      # Development
      go-task
      golangci-lint

      # Required for Sui CLI (Move compilation)
      git
      # Go 1.27.5+ + tools
      go_1_27
      gopls
      mockgen

      # bun for typescript examples
      bun

      # Keep adding as needed

      # Sui CLI custom derivation
      (pkgs.callPackage ./sui.nix {})
    ]
    ++ lib.optionals stdenv.hostPlatform.isDarwin [
      libiconv
    ];

  shellHook = ''
    >&2 echo "Setting up clean Go environment (disabling GVM)..."
    # Unset GVM environment leakage
    unset GOROOT
    unset GOPATH
    unset GOTOOLDIR
    # Require Go 1.27.5; allow toolchain auto-selection to upgrade if needed
    export GOTOOLCHAIN=auto
    # Add Nix-provided Go binary path to ensure consistency
    export PATH=$(go env GOROOT)/bin:$PATH
    # Debug info
    >&2 echo "Using Go at: $(which go)"
    >&2 go version
    required_go="1.27.5"
    current_go=$(go version | awk '{print $3}' | sed 's/go//')
    if [ "$(printf '%s\n' "$required_go" "$current_go" | sort -V | head -n1)" != "$required_go" ]; then
      >&2 echo "Go $current_go found, but >= $required_go is required. Update Nix or go_1_27."
      return 1
    fi
    >&2 bun --version
    # use upstream golangci-lint config from core Chainlink repository, overriding the local prefixes
    alias golint="golangci-lint run --config <(curl -sSL https://raw.githubusercontent.com/smartcontractkit/chainlink/develop/.golangci.yml | yq e '.formatters.settings.goimports.local-prefixes = [\"github.com/smartcontractkit/chainlink-ton\"]' -) --path-mode \"abs\""
    >&2 echo ""
    >&2 echo "You can lint your code with:"
    >&2 echo "    cd relayer && golint ./..."
    >&2 echo "    cd integration-tests && golint ./..."
    >&2 echo ""
  '';
})
