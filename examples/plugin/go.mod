module github.com/shelterbelt/majic-cli/examples/plugin/myplugin

go 1.25.0

replace github.com/shelterbelt/majic-cli/majic => ../../majic

require (
	github.com/shelterbelt/majic-cli/majic v1.0.2
	github.com/spf13/cobra v1.10.2
)

require (
	github.com/inconshreveable/mousetrap v1.1.0 // indirect
	github.com/magiconair/properties v1.19.0 // indirect
	github.com/spf13/pflag v1.1.0
)
