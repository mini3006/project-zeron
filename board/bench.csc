# Appended to the pinned board configuration.
function custom_kernel_config__zeron_cameras() {
    kernel_config_modifying_hashes+=("zeron-csi0-sensors=v1")
    [[ -f .config ]] || return 0
    opts_y+=("VIDEO_GC2053" "VIDEO_GC4653" "VIDEO_IMX415" "VIDEO_OV8858" "VIDEO_DW9714" "USB_VIDEO_CLASS" "ROCKCHIP_RKNPU")
}

function post_family_config__zeron_tools() {
    add_packages_to_image $(cat "$USERPATCHES_PATH/zeron/packages")
}

function post_customize_image__zeron_tools() {
    bash "$USERPATCHES_PATH/zeron/provision.sh" "$SDCARD" armbian ||
        exit_with_error "Failed to provision Zero N"
}
