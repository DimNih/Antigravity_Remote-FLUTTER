.PHONY: help get analyze test bridge-test bridge-demo run-linux run-web build-web build-linux

help:
	@echo "Antigravity Remote — Dev Commands"
	@echo "  make get          Install Flutter packages"
	@echo "  make analyze      Run flutter analyze"
	@echo "  make test         Run Flutter + Python bridge tests"
	@echo "  make bridge-test  Run companion bridge unit tests"
	@echo "  make bridge-demo  Run companion bridge in demo mode"
	@echo "  make run-linux    Run Flutter app on Linux desktop"
	@echo "  make run-web      Run Flutter app on Chrome"
	@echo "  make build-web    Build release web bundle"
	@echo "  make build-linux  Build release Linux bundle"

get:
	flutter pub get

analyze:
	flutter analyze

bridge-test:
	python3 -m unittest discover -s bridge -v

test: bridge-test
	flutter test

bridge-demo:
	python3 bridge/antigravity_bridge.py --demo

run-linux:
	flutter run -d linux

run-web:
	flutter run -d chrome

build-web:
	flutter build web --release

build-linux:
	flutter build linux --release

