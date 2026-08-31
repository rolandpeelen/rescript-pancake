.DEFAULT_GOAL := help

.PHONY: help
help: ## Print this help message
	@echo "List of available make commands";
	@echo "";
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-15s\033[0m %s\n", $$1, $$2}';
	@echo "";

.PHONY: create-switch
create-switch: ## Create the ReScript-compatible PPX switch
	opam switch create . 4.14.2 -y --deps-only

.PHONY: init
init: create-switch install ## Configure everything to develop this repository in local

.PHONY: install
install: ## Install development dependencies
	opam install -y . --deps-only
	bun install

.PHONY: test
test: ## Run property-based tests
	bun run test

.PHONY: build
build: ## Build the project
	bun run build

.PHONY: build_verbose
build_verbose: ## Build the project
	opam exec -- dune build ppx_src/pancake_ppx_bin.exe --verbose
	rescript build -verbose
	rescript build -verbose test

.PHONY: clean
clean: ## Clean build artifacts and other generated files
	rescript clean
	rescript clean test
	opam exec -- dune clean

.PHONY: format
format: ## Format ReScript sources
	bun run format

.PHONY: format-check
format-check: ## Checks if format is correct
	bun run format:check

.PHONY: watch
watch: ## Watch for the filesystem and rebuild on every change
	bun run tdd
