# Git密钥清理脚本

# 安装 git-filter-repo (如果尚未安装)
# pip install git-filter-repo

# 从Git历史中彻底删除包含密钥的文件
git filter-repo --path .env.production --invert-paths
git filter-repo --path backend/.env --invert-paths

# 或者使用BFG Repo-Cleaner
# 下载BFG: https://github.com/rtyley/bfg-repo-cleaner
# java -jar bfg.jar --delete-files .env.production
# java -jar bfg.jar --delete-files backend/.env
# git reflog expire --expire=now --all && git gc --prune=now --aggressive