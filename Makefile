APP   := $(CURDIR)/gapper.app
BIN   := $(APP)/Contents/MacOS/gapper
AGENT := $(HOME)/Library/LaunchAgents/com.gapper.plist
# A real signing identity keeps the Input Monitoring grant across rebuilds.
# Without one, use SIGN=- (ad-hoc) and re-grant after each rebuild.
SIGN  ?= Apple Development

.PHONY: build install uninstall

build: $(BIN)

$(BIN): main.swift Info.plist
	mkdir -p "$(APP)/Contents/MacOS"
	cp Info.plist "$(APP)/Contents/"
	swiftc -O -swift-version 6 main.swift -o "$(BIN)"
	codesign -f -s "$(SIGN)" "$(APP)"

install: $(BIN)
	cp com.gapper.plist "$(AGENT)"
	plutil -replace ProgramArguments -json '["$(BIN)"]' "$(AGENT)"
	plutil -replace StandardOutPath -string "$(HOME)/Library/Logs/gapper.log" "$(AGENT)"
	launchctl bootout gui/$$(id -u) "$(AGENT)" 2>/dev/null || true
	launchctl bootstrap gui/$$(id -u) "$(AGENT)"

uninstall:
	launchctl bootout gui/$$(id -u) "$(AGENT)" 2>/dev/null || true
	rm -f "$(AGENT)"
