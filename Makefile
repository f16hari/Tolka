.PHONY: build run install test prepare screenshots

build run install test prepare screenshots:
	@bash Scripts/build.sh $@
