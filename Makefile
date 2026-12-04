APP   := $(CURDIR)/gapper.app
AGENT := $(HOME)/Library/LaunchAgents/com.gapper.plist
# A real signing identity keeps the Input Monitoring grant across rebuilds.
# Without one, use SIGN=- (ad-hoc) and re-grant after each rebuild.
SIGN  ?= Apple Development

$(APP): main.swift Info.plist
	mkdir -p $(APP)/Contents/MacOS
	cp Info.plist $(APP)/Contents/
	swiftc -O main.swift -o $(APP)/Contents/MacOS/gapper
	codesign -f -s "$(SIGN)" $(APP)

install: $(APP)
	sed -e 's#__APP__#$(APP)#' -e 's#__HOME__#$(HOME)#' com.gapper.plist > $(AGENT)
	launchctl bootout gui/$$(id -u) $(AGENT) 2>/dev/null || true
	launchctl bootstrap gui/$$(id -u) $(AGENT)

uninstall:
	launchctl bootout gui/$$(id -u) $(AGENT) 2>/dev/null || true
	rm -f $(AGENT)
