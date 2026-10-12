SIM ?= platform=iOS Simulator,name=iPhone 17 Pro

.PHONY: generate build test

generate:
	xcodegen generate

build: generate
	xcodebuild build -scheme MoneyLens -destination '$(SIM)'

test: generate
	xcodebuild test -scheme MoneyLens -destination '$(SIM)'
