#!/bin/bash
# Manual repack. Accept only successful dispatches of this workflow on main.
source boards/my-board/common.sh
[[ $RUN_IDS =~ ^[0-9]+,[0-9]+,[0-9]+,[0-9]+$ ]] || {
    echo "请按 uboot,kernel,dtb,rootfs 顺序填写四个运行 ID" >&2
    exit 2
}
IFS=, read -ra ids <<< "$RUN_IDS"
for i in "${!components[@]}"; do
    id=${ids[i]}
    name=${components[i]}
    gh api "repos/$GITHUB_REPOSITORY/actions/runs/$id" |
        jq -e --arg repo "$GITHUB_REPOSITORY" '
            .head_repository.full_name == $repo and
            .head_branch == "main" and .event == "workflow_dispatch" and
            .path == ".github/workflows/my-board.yml" and .conclusion == "success"
        ' >/dev/null
    gh run download "$id" --repo "$GITHUB_REPOSITORY" -n "my-board-$name" -D "$OUT/$name"
done
