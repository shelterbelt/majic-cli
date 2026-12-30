# majic-cli

*Because who doesn't need a bespoke CLI to handle day-to-day tasks?*

> My primary motivation for this project is learning [Go](https://go.dev), and I'm really enjoying the experience. :tada:  There's a good chance I'll have better-informed opinions about my implementation choices as I gain more experience with the language, so conventions and patterns in the project are likely to evolve over time.

## Overview

A general-purpose command-line interface application with a modular architecture to facilitate easily adding new commands.

**majic** provides:

- robust command-line interface behavior via [Cobra](https://github.com/spf13/cobra)
- functionality to simplify processing directories of files and their contents 
- a drop-in plugin architecture based on [Go plugins](https://pkg.go.dev/plugin)

## Concepts

**majic** is built with extensibility as its primary objective. The tool is intended to provide a foundation to build small, simple actions that can be quickly deployed and combined to create robust functionality without requiring changes to **majic** itself.

There are three primary elements to **majic**'s code:

- [Helpers](#helpers)
- [Processors](#processors)
- [Plugins](#plugins)

### Helpers

Helpers in **majic** are essentially little more than [Go packages](https://go.dev/doc/effective_go#package-names) that serve as an API facade for the category of functionality provided by the Helper.  The majority of **majic**'s functionality is implemented in [Helpers](./majic/helpers).

**majic** includes a handful of embedded helper packages that provide the base capabilities of the application:

- [`core`](./majic/helpers/core/core.go): configuration, output, and general error handling
- [`file`](./majic/helpers/file/file.go): reading and modifying directories of files and file contents
- [`plugin`](./majic/helpers/plugin/plugin.go): adding functionality via plugins

### Processors

Processors are structure instances that conform to the [`Processor`](./majic/helpers/core/core.go#L18-L20) interface or specialized extensions of the [`Processor`](./majic/helpers/core/core.go#L18-L20) interface.

[*Base Processor interface*](./majic/helpers/core/core.go#L18-L20)
```
type Processor interface {
	Initialize(flags *pflag.FlagSet)
}
```

[*Example of a specialized Processor interface*](./majic/helpers/file/file.go#L19-L30)
```
type FileProcessor interface {
	Initialize(flags *pflag.FlagSet)
	ShouldProcessFile(fileName string) bool
	UseGeneratedFileNames() bool
	PreprocessNewTargetFile(file *os.File)
	TargetFileName() string
	ProcessLine(input string) string
	Reset()
}
```

These interfaces enable inserting different behavior into otherwise functionally similar operations, such as applying different formatting rules to all files in a directory of files.

### Plugins

Plugins are external modules that implement the [`MajicPlugin`](./majic/helpers/plugin/plugin.go#L17-L19) interface and are compiled into a separate binary from the **majic** executable.

```
type MajicPlugin interface {
	Register() []string
}
```

Adding functionality to **majic** is done by adding a structure that implements the [`MajicPlugin`](./majic/helpers/plugin/plugin.go#L17-L19) interface to an application and then exposing a public variable of that `struct` type named `Plugin` in the application's `main` package.

```
type myplugin struct {
}

// Implement MajicPlugin interface
func (plugin *myplugin) Register() []string {
	return []string{"Command1Cmd", "Command2Cmd", "Command3Cmd"}
}

var Plugin myplugin
```

In the `Register` function, return a slice of `string`s listing the names of the Cobra Command variables that define the commands for the plugin.

Build the application as a plugin using: 

```
go build -buildmode=plugin
```

On macOS, link the plugin externally without chained fixups. Otherwise `majic` may fail to start with `chained fixups, seg_count does not match number of segments`:

```
go build -buildmode=plugin -ldflags='-linkmode=external -extldflags=-Wl,-no_fixup_chains'
```

The **majic** executable and every plugin must be built with the same Go version and the same versions of shared dependencies, so rebuild them together.

Then copy the resulting `*.so` binary to **majic's** plugins directory (default: `~/.majic/plugins`).

A sample plugin implementation is included in [examples](./examples)

## CI/CD

Releases of the repository are tagged `vX.Y.Z`. The Go module lives in the `majic/` folder, so Go reads its versions from `majic/vX.Y.Z` tags. A push or merge to `main` deploys and publishes nothing.

Every pull request and every push to `main` ends in one check, `ci-ok`. With Go 1.26 on Linux it builds and vets the CLI, then vets the example plugin and builds it as a plugin. It runs the tests of both and states how many ran (there are none yet, so the count is zero), and shows their coverage in the run summary and in a pull request comment. It then loads the example plugin into the CLI built from the same source: the plugin must load without a warning and add the commands `files` and `sayhi`. `ci-ok` is red when a step fails or a job is skipped, and merging to `main` needs a pull request with a green `ci-ok`.

### Security checks

`ci-ok` also covers the job `security`, which reports on:

- the Go code of both modules and the workflow code, read by CodeQL;
- the modules that `majic/go.mod` and `examples/plugin/go.mod` require;
- the workflows;
- on a pull request, what GitHub's dependency review knows about the packages
  that the change adds.

Secrets are checked by GitGuardian on pull requests and on pushes, and GitHub's
push protection refuses a push that holds a secret it recognises.

| When | What it compares with |
|---|---|
| Pull request | The base branch: only what the change brings counts as new. |
| Push to `main` | The commit before the push, and the baseline for CodeQL. |
| Mondays, and by hand (`security.yml`) | The baseline. All findings of `main` are listed. |

The weekly run also lists, under "Reachable in this code", what `govulncheck`
finds that the code of each module can reach. That list does not turn a run red.

The check turns red for a new finding of high, critical or unknown severity.
For CodeQL that is a high or critical security severity, or the level error on a
rule without one. Other findings are listed only. It is also red when a scan
cannot run or be read, when an accepted finding has expired, and when
GitGuardian does not report success. A push to `main` without a pull request is
red until it has been scanned, see
[a push without a pull request](https://github.com/shelterbelt/ci-workflows#a-push-without-a-pull-request).

To accept a finding, add an entry to the list `accepted` in
`.github/security-accept.json`. The report of a red run offers the line to paste:

```json
{"id": "<rule or advisory>", "path": "<file>", "package": "<package, if one>", "reason": "<why it is acceptable>", "expires": "YYYY-MM-DD"}
```

The reason and the date are required, and after the date the check is red again.
The entry may be part of the pull request that brings the finding in. Dismissing
an alert in GitHub's Security tab does not turn the check green.

`.github/security-baseline.json` holds what was there when the scans came in.
For CodeQL it holds alert numbers only. Those findings do not turn the check
red; the summary of the weekly run lists them.

### Dependency updates

Renovate reads `renovate.json` and, once it is switched on for this repository,
looks for new versions weekly: the Go modules that `majic/go.mod` requires, the
runner images and the GitHub Actions. It proposes a version after it has been
out for seven days. A security fix that GitHub raises an alert for can come at
any time, without that wait.

| Update | What happens |
|---|---|
| Patch and minor versions of Go modules | One pull request for all of them, which merges itself when `ci-ok` is green |
| Major versions, and minor versions of a `0.x` module | Waits for you, one pull request each |
| GitHub Actions and runner images | Waits for you |
| A new minor version of Go in the workflows | Waits for you |

**A merge deploys and publishes nothing.** The plugins and a `go install` get
the new versions only after you publish the next `majic/vX.Y.Z` tag.

The example plugin takes `majic` and the packages it shares with it from the CLI
module, through the `replace` line of its `go.mod`. The bot does not update them
there on their own: it runs `go mod tidy` in the example after it has updated
the CLI. A security fix may still be offered for the example itself; if that
pull request is red at the example, run `go mod tidy` in `examples/plugin` on
its branch.

A module that an update needs moves with it, also a `0.x` module, and the `go`
line of `go.mod` moves up when a new version asks for a newer Go.

### Left out

| Step | Why |
|---|---|
| Deploy | This is a command-line tool that people build themselves |
| Prebuilt binaries | A plugin loads only into a CLI built from the same source with the same Go version, so users build both |
| Minimum coverage | Coverage is reported without a required level |
