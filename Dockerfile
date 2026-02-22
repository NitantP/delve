ARG BUILD_WORKDIR="/build"
ARG RUN_WORKDIR="/app"

#=====================
#  BUILD: Backend
#=====================
FROM rust:1.93-slim-bookworm AS build-backend

ARG BUILD_WORKDIR
WORKDIR $BUILD_WORKDIR

COPY Cargo.lock Cargo.toml rust-toolchain.toml .
COPY crates/delve-emulator/ crates/delve-server/ ./

RUN ["cargo", "build"]

#=====================
# BUILD: WebAssembly
#=====================
FROM rust:1.93-slim-bookworm AS build-wasm

ARG BUILD_WORKDIR
ARG WASM_PACK_VERSION=0.14.0

WORKDIR $BUILD_WORKDIR

COPY Cargo.lock Cargo.toml rust-toolchain.toml .
COPY crates/delve-wasm/ ./

# install (curl and) wasm-pack
RUN apt-get update && apt-get install -y --no-install-recommends curl \
      && rm -rf /var/lib/apt/lists/*
RUN curl -fsSL https://github.com/drager/wasm-pack/releases/download/v${WASM_PACK_VERSION}/wasm-pack-v${WASM_PACK_VERSION}-x86_64-unknown-linux-musl.tar.gz \
      | tar -xz --strip-components=1 -C /usr/local/bin \
        wasm-pack-v${WASM_PACK_VERSION}-x86_64-unknown-linux-musl/wasm-pack
# TODO: enable `wasm-pack` build once we begin implementation and add dependencies
# RUN ["wasm-pack", "build", "--out-dir", "${BUILD_WORKDIR}/pkg"]
RUN ["mkdir", "-p", "pkg"]

#=====================
# BUILD: Frontend
#=====================
FROM node:22.22.0-bookworm-slim AS build-frontend

ARG BUILD_WORKDIR

WORKDIR $BUILD_WORKDIR

COPY frontend/ ./
# pull in WebAssembly files for bundling
COPY --from=build-wasm $BUILD_WORKDIR/pkg .

RUN ["npm", "ci"]
RUN ["npm", "run", "build"]

#=====================
# RUN
#=====================
FROM debian:bookworm-slim

ARG BUILD_WORKDIR
ARG RUN_WORKDIR

COPY --from=build-backend  $BUILD_WORKDIR/target $RUN_WORKDIR/backend
COPY --from=build-frontend $BUILD_WORKDIR/dist $RUN_WORKDIR/frontend

CMD "ls $RUN_WORKDIR && ls $RUN_WORKDIR/backend && ls $RUN_WORKDIR/frontend"
