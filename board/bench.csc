# Appended to the pinned board configuration.
function post_family_config__zeron_tools() {
    add_packages_to_image $(cat "$USERPATCHES_PATH/zeron/packages")
}

function post_customize_image__zeron_tools() {
    bash "$USERPATCHES_PATH/zeron/provision.sh" "$SDCARD" armbian ||
        exit_with_error "Failed to provision Zero N"
}
