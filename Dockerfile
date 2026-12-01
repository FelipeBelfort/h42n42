# Official OCaml image, pinned to the OCaml 5.5 compiler.
# Multi-architecture: works on amd64 and arm64 hosts.
FROM ocaml/opam:debian-13-ocaml-5.5

# Install Eliom (pulls ocsigenserver, js_of_ocaml, lwt, tyxml) and the
# storage backend the server configuration loads. Versions are pinned so
# the build does not change when new releases come out.
# This layer only depends on this line, so editing the sources does not
# reinstall the packages.
RUN opam update \
 && opam install -y --confirm-level=unsafe-yes \
      eliom.13.0.0 \
      ocsipersist-sqlite-config.3.1.2 \
 && opam clean -a -c -s --logs

WORKDIR /home/opam/h42n42

# Build files first, then sources, and compile.
# "opam exec --" runs a command with the opam switch's environment (PATH,
# OCaml library paths), which plain RUN/CMD commands do not have.
COPY --chown=opam:opam Makefile h42n42.conf.in ./
COPY --chown=opam:opam src ./src
COPY --chown=opam:opam static ./static
RUN opam exec -- make

EXPOSE 8080

# Run the server in the foreground (it would otherwise exit the container).
CMD ["opam", "exec", "--", "ocsigenserver", "-c", "local/h42n42.conf"]
