# SPDX-License-Identifier: GPL-2.0-only
# Copyright (C) 2026-present Team LibreELEC (https://libreelec.tv)

PKG_NAME="mold-reusable"
PKG_LICENSE="MIT"
PKG_SITE="https://github.com/rui314/mold"
PKG_LONGDESC="Prebuilt mold:host."

reusable_archive_package mold

makeinstall_host() {
  mkdir -p ${TOOLCHAIN}/${TARGET_NAME}/bin
    cp -a ${PKG_BUILD}/target/bin/* ${TOOLCHAIN}/${TARGET_NAME}/bin
  mkdir -p ${TOOLCHAIN}/lib
    cp -a ${PKG_BUILD}/lib/* ${TOOLCHAIN}/lib
}

post_makeinstall_host() {
  mkdir -p ${TOOLCHAIN}/bin
    ln -sf ${TOOLCHAIN}/${TARGET_NAME}/bin/mold ${TARGET_PREFIX}ld.mold
}
