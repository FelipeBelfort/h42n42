NAME = h42n42
PORT = 8080

SRC_DIR   = src
OBJ_DIR   = obj
BUILD_DIR = local

# ---------------------------------------------------------------------------- #
#  Sources                                                                      #
# ---------------------------------------------------------------------------- #

# In dependency order: a file can only use the modules listed before it.
SRCS = $(SRC_DIR)/config.eliom \
       $(SRC_DIR)/clock.eliom \
       $(SRC_DIR)/settings.eliom \
       $(SRC_DIR)/stats.eliom \
       $(SRC_DIR)/creet.eliom \
       $(SRC_DIR)/dashboard.eliom \
       $(SRC_DIR)/controls.eliom \
       $(SRC_DIR)/game.eliom \
       $(SRC_DIR)/h42n42.eliom

# ocamlfind packages (js_of_ocaml-ppx provides the obj##method syntax)
PKGS = -package js_of_ocaml-ppx

# ---------------------------------------------------------------------------- #
#  Objects                                                                      #
# ---------------------------------------------------------------------------- #

# Each .eliom file is compiled twice: once for the server, once for the
# client (browser). The Eliom tools read these directories from the
# environment, hence "export".
export ELIOM_SERVER_DIR = $(OBJ_DIR)/server
export ELIOM_CLIENT_DIR = $(OBJ_DIR)/client
export ELIOM_TYPE_DIR   = $(OBJ_DIR)/server

SERVER_OBJS = $(SRCS:%.eliom=$(ELIOM_SERVER_DIR)/%.cmo)
CLIENT_OBJS = $(SRCS:%.eliom=$(ELIOM_CLIENT_DIR)/%.cmo)
DEPS        = $(SRCS:%.eliom=$(OBJ_DIR)/deps/%.d)

SERVER = $(BUILD_DIR)/$(NAME).cma
CLIENT = $(BUILD_DIR)/www/$(NAME).js
CONF   = $(BUILD_DIR)/$(NAME).conf

# ---------------------------------------------------------------------------- #
#  Rules                                                                        #
# ---------------------------------------------------------------------------- #

all: $(SERVER) $(CLIENT) $(CONF)

# Server side: a library loaded by ocsigenserver
$(SERVER): $(SERVER_OBJS)
	@mkdir -p $(dir $@)
	eliomc -a -o $@ $^

# Client side: one JavaScript file served to the browser
$(CLIENT): $(CLIENT_OBJS)
	@mkdir -p $(dir $@)
	js_of_eliom -ppx $(PKGS) -o $@ $^

# Server configuration, generated from the .conf.in template
$(CONF): $(NAME).conf.in Makefile
	@mkdir -p $(BUILD_DIR)/log $(BUILD_DIR)/data
	sed -e 's|%%PORT%%|$(PORT)|g' \
	    -e 's|%%BUILD%%|$(BUILD_DIR)|g' \
	    -e 's|%%NAME%%|$(NAME)|g' $< > $@

# Compiling for the server also records which modules this file uses
# (like -MMD in C), so that changing one file rebuilds the files using it.
$(ELIOM_SERVER_DIR)/%.cmo: %.eliom
	eliomc -ppx $(PKGS) -I $(dir $@) -c $<
	@mkdir -p $(dir $(OBJ_DIR)/deps/$*)
	@eliomdep -server -ppx $(PKGS) -I $(SRC_DIR) $< | grep -v type_mli | grep '\.cmo' \
	  | sed 's|$(SRC_DIR)/|$(ELIOM_SERVER_DIR)/$(SRC_DIR)/|g' > $(OBJ_DIR)/deps/$*.d
	@eliomdep -client -ppx $(PKGS) -I $(SRC_DIR) $< | grep -v type_mli | grep '\.cmo' \
	  | sed 's|$(SRC_DIR)/|$(ELIOM_CLIENT_DIR)/$(SRC_DIR)/|g' >> $(OBJ_DIR)/deps/$*.d

# Types of the values the server sends to the client (written ~%x in the
# code). The client compilation needs them; eliomc -infer writes them.
$(ELIOM_TYPE_DIR)/%.type_mli: %.eliom $(ELIOM_SERVER_DIR)/%.cmo
	eliomc -ppx $(PKGS) -I $(dir $@) -infer $<

$(ELIOM_CLIENT_DIR)/%.cmo: %.eliom $(ELIOM_TYPE_DIR)/%.type_mli
	js_of_eliom -ppx $(PKGS) -I $(dir $@) -c $<

run: all
	ocsigenserver -c $(CONF)

clean:
	rm -rf $(OBJ_DIR)

fclean: clean
	rm -rf $(BUILD_DIR)

re: fclean all

# ---------------------------------------------------------------------------- #
#  Docker                                                                       #
# ---------------------------------------------------------------------------- #

up:
	docker compose up --build -d

down:
	docker compose down

logs:
	docker compose logs -f

dclean:
	docker compose down --remove-orphans

dfclean:
	docker compose down --remove-orphans --rmi all

dre: dfclean up

-include $(DEPS)

.PHONY: all run clean fclean re up down logs dclean dfclean dre
