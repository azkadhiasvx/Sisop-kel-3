mkdir -p app configs scripts systemd tests
touch app/.gitkeep configs/.gitkeep scripts/.gitkeep systemd/.gitkeep tests/.gitkeep

cat << 'EOF' > .gitignore
.env
*.log
*.sql.gpg
__pycache__/
*.pyc
.DS_Store
EOF
