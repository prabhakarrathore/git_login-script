#!/bin/bash

# Git Login Manager - Simplify Git Authentication
# Supports HTTPS credential caching, SSH keys, and Git configuration

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# Function to print colored messages
print_success() { echo -e "${GREEN}✓ $1${NC}"; }
print_error() { echo -e "${RED}✗ $1${NC}"; }
print_info() { echo -e "${BLUE}ℹ $1${NC}"; }
print_warning() { echo -e "${YELLOW}⚠ $1${NC}"; }

# Function to check if Git is installed
check_git_installed() {
    if ! command -v git &> /dev/null; then
        print_error "Git is not installed. Please install Git first."
        exit 1
    fi
    print_success "Git is installed ($(git --version))"
}

# Function to check current Git configuration
check_git_config() {
    echo ""
    print_info "=== Current Git Configuration ==="
    
    local git_user=$(git config --global user.name 2>/dev/null)
    local git_email=$(git config --global user.email 2>/dev/null)
    
    if [ -n "$git_user" ]; then
        print_success "Username: $git_user"
    else
        print_warning "Username: Not configured"
    fi
    
    if [ -n "$git_email" ]; then
        print_success "Email: $git_email"
    else
        print_warning "Email: Not configured"
    fi
}

# Function to check HTTPS credential status
check_https_credentials() {
    echo ""
    print_info "=== HTTPS Credential Status ==="
    
    local credential_helper=$(git config --global credential.helper 2>/dev/null)
    
    if [ -n "$credential_helper" ]; then
        print_success "Credential helper configured: $credential_helper"
    else
        print_warning "No credential helper configured"
    fi
}

# Function to check SSH key status
check_ssh_keys() {
    echo ""
    print_info "=== SSH Key Status ==="
    
    if [ -f ~/.ssh/id_ed25519.pub ]; then
        print_success "SSH key found: ~/.ssh/id_ed25519.pub"
        echo ""
        echo "Your public SSH key:"
        cat ~/.ssh/id_ed25519.pub
    elif [ -f ~/.ssh/id_rsa.pub ]; then
        print_success "SSH key found: ~/.ssh/id_rsa.pub"
        echo ""
        echo "Your public SSH key:"
        cat ~/.ssh/id_rsa.pub
    else
        print_warning "No SSH keys found"
    fi
    
    # Check if SSH agent is running
    if ssh-add -l &>/dev/null; then
        print_success "SSH agent is running with loaded keys"
    else
        print_warning "SSH agent not running or no keys loaded"
    fi
}

# Function to configure Git user information
configure_git_user() {
    echo ""
    print_info "=== Configure Git User Information ==="
    
    local current_name=$(git config --global user.name 2>/dev/null)
    local current_email=$(git config --global user.email 2>/dev/null)
    
    if [ -n "$current_name" ]; then
        print_info "Current username: $current_name"
        read -p "Keep this username? (y/n): " keep_name
        if [[ ! $keep_name =~ ^[Yy]$ ]]; then
            read -p "Enter your Git username: " git_username
            git config --global user.name "$git_username"
            print_success "Username updated to: $git_username"
        else
            print_success "Keeping existing username"
        fi
    else
        read -p "Enter your Git username: " git_username
        git config --global user.name "$git_username"
        print_success "Username set to: $git_username"
    fi
    
    if [ -n "$current_email" ]; then
        print_info "Current email: $current_email"
        read -p "Keep this email? (y/n): " keep_email
        if [[ ! $keep_email =~ ^[Yy]$ ]]; then
            read -p "Enter your Git email: " git_email
            git config --global user.email "$git_email"
            print_success "Email updated to: $git_email"
        else
            print_success "Keeping existing email"
        fi
    else
        read -p "Enter your Git email: " git_email
        git config --global user.email "$git_email"
        print_success "Email set to: $git_email"
    fi
}

# Function to setup HTTPS credential caching
setup_https_credentials() {
    echo ""
    print_info "=== Setup HTTPS Credential Caching ==="
    
    local current_helper=$(git config --global credential.helper 2>/dev/null)
    
    if [ -n "$current_helper" ]; then
        print_info "Current credential helper: $current_helper"
        read -p "Reconfigure credential helper? (y/n): " reconfigure
        if [[ ! $reconfigure =~ ^[Yy]$ ]]; then
            print_success "Keeping existing configuration"
            return
        fi
    fi
    
    echo ""
    echo "Choose credential storage method:"
    echo "1) Cache (stores in memory for specified time)"
    echo "2) Store (stores permanently in plain text - less secure)"
    echo "3) Cancel"
    read -p "Enter your choice (1-3): " cred_choice
    
    case $cred_choice in
        1)
            read -p "Cache timeout in seconds (default 86400 = 24 hours): " timeout
            timeout=${timeout:-86400}
            git config --global credential.helper "cache --timeout=$timeout"
            print_success "Credential caching enabled for $timeout seconds"
            print_info "Your credentials will be stored in memory after first use"
            ;;
        2)
            git config --global credential.helper store
            print_success "Credential store enabled"
            print_warning "Credentials will be stored in ~/.git-credentials in plain text"
            ;;
        3)
            print_info "Cancelled"
            ;;
        *)
            print_error "Invalid choice"
            ;;
    esac
}

# Function to setup SSH keys
setup_ssh_keys() {
    echo ""
    print_info "=== Setup SSH Key Authentication ==="
    
    # Check for existing keys
    if [ -f ~/.ssh/id_ed25519.pub ] || [ -f ~/.ssh/id_rsa.pub ]; then
        print_warning "SSH keys already exist"
        read -p "Generate new SSH key? This will replace existing keys (y/n): " generate_new
        if [[ ! $generate_new =~ ^[Yy]$ ]]; then
            print_info "Using existing SSH keys"
            
            # Display existing key
            if [ -f ~/.ssh/id_ed25519.pub ]; then
                echo ""
                echo "Your public SSH key (id_ed25519.pub):"
                cat ~/.ssh/id_ed25519.pub
            elif [ -f ~/.ssh/id_rsa.pub ]; then
                echo ""
                echo "Your public SSH key (id_rsa.pub):"
                cat ~/.ssh/id_rsa.pub
            fi
            
            # Test SSH connection
            echo ""
            read -p "Test SSH connection to GitHub? (y/n): " test_ssh
            if [[ $test_ssh =~ ^[Yy]$ ]]; then
                test_github_ssh
            fi
            return
        fi
    fi
    
    # Generate new SSH key
    echo ""
    local git_email=$(git config --global user.email 2>/dev/null)
    if [ -z "$git_email" ]; then
        read -p "Enter your email for SSH key: " git_email
    else
        print_info "Using email from Git config: $git_email"
    fi
    
    echo ""
    echo "Choose SSH key type:"
    echo "1) Ed25519 (recommended, more secure and faster)"
    echo "2) RSA 4096 (traditional, widely supported)"
    read -p "Enter your choice (1-2): " key_type
    
    case $key_type in
        1)
            ssh-keygen -t ed25519 -C "$git_email" -f ~/.ssh/id_ed25519
            print_success "Ed25519 SSH key generated"
            key_file=~/.ssh/id_ed25519
            ;;
        2)
            ssh-keygen -t rsa -b 4096 -C "$git_email" -f ~/.ssh/id_rsa
            print_success "RSA 4096 SSH key generated"
            key_file=~/.ssh/id_rsa
            ;;
        *)
            print_error "Invalid choice"
            return
            ;;
    esac
    
    # Start SSH agent and add key
    echo ""
    print_info "Starting SSH agent and adding key..."
    eval "$(ssh-agent -s)"
    ssh-add "$key_file"
    print_success "SSH key added to agent"
    
    # Display public key
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    print_success "Your public SSH key (copy this to GitHub/GitLab):"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    cat "${key_file}.pub"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    
    print_info "To add this key to GitHub:"
    echo "  1. Go to https://github.com/settings/keys"
    echo "  2. Click 'New SSH key'"
    echo "  3. Paste the key above"
    echo ""
    
    read -p "Press Enter after adding the key to GitHub..."
    
    # Test SSH connection
    test_github_ssh
}

# Function to remove SSH keys
remove_ssh_keys() {
    echo ""
    print_info "=== Remove SSH Keys ==="
    
    # Check for existing keys
    local keys_found=()
    local key_files=()
    
    if [ -f ~/.ssh/id_ed25519 ]; then
        keys_found+=("Ed25519 (~/.ssh/id_ed25519)")
        key_files+=("$HOME/.ssh/id_ed25519")
    fi
    
    if [ -f ~/.ssh/id_rsa ]; then
        keys_found+=("RSA (~/.ssh/id_rsa)")
        key_files+=("$HOME/.ssh/id_rsa")
    fi
    
    if [ -f ~/.ssh/id_ecdsa ]; then
        keys_found+=("ECDSA (~/.ssh/id_ecdsa)")
        key_files+=("$HOME/.ssh/id_ecdsa")
    fi
    
    if [ -f ~/.ssh/id_dsa ]; then
        keys_found+=("DSA (~/.ssh/id_dsa)")
        key_files+=("$HOME/.ssh/id_dsa")
    fi
    
    if [ ${#keys_found[@]} -eq 0 ]; then
        print_warning "No SSH keys found"
        return
    fi
    
    echo ""
    print_warning "Found the following SSH keys:"
    for key in "${keys_found[@]}"; do
        echo "  - $key"
    done
    
    echo ""
    print_warning "This will remove both private and public keys!"
    read -p "Are you sure you want to remove these keys? (y/n): " confirm
    
    if [[ ! $confirm =~ ^[Yy]$ ]]; then
        print_info "Cancelled"
        return
    fi
    
    echo ""
    print_info "Removing SSH keys..."
    
    # Remove keys from SSH agent first
    for key_file in "${key_files[@]}"; do
        if [ -f "$key_file" ]; then
            # Try to remove from SSH agent
            ssh-add -d "$key_file" 2>/dev/null && print_success "Removed from SSH agent: $(basename $key_file)"
            
            # Remove private key
            rm -f "$key_file"
            print_success "Removed: $key_file"
            
            # Remove public key
            if [ -f "${key_file}.pub" ]; then
                rm -f "${key_file}.pub"
                print_success "Removed: ${key_file}.pub"
            fi
        fi
    done
    
    # List remaining keys in SSH agent
    echo ""
    if ssh-add -l &>/dev/null; then
        print_info "Remaining keys in SSH agent:"
        ssh-add -l
    else
        print_success "All keys removed from SSH agent"
    fi
    
    echo ""
    print_success "SSH keys removed successfully!"
    print_info "You may need to remove the public key from GitHub/GitLab:"
    echo "  GitHub: https://github.com/settings/keys"
    echo "  GitLab: https://gitlab.com/-/profile/keys"
}

# Function to test GitHub SSH connection
test_github_ssh() {
    echo ""
    print_info "Testing SSH connection to GitHub..."
    
    if ssh -T git@github.com 2>&1 | grep -q "successfully authenticated"; then
        print_success "SSH connection to GitHub successful!"
    else
        print_warning "SSH connection test completed. Check the output above."
    fi
}

# Function to clear HTTPS credentials
clear_credentials() {
    echo ""
    print_info "=== Clear Stored Credentials ==="
    
    print_warning "This will remove all stored Git credentials"
    read -p "Are you sure you want to continue? (y/n): " confirm
    
    if [[ ! $confirm =~ ^[Yy]$ ]]; then
        print_info "Cancelled"
        return
    fi
    
    # Clear credential cache
    if git config --global credential.helper | grep -q "cache"; then
        echo ""
        print_info "Clearing credential cache..."
        git credential-cache exit 2>/dev/null
        print_success "Credential cache cleared"
    fi
    
    # Remove stored credentials file
    if [ -f ~/.git-credentials ]; then
        echo ""
        print_info "Removing stored credentials file..."
        rm -f ~/.git-credentials
        print_success "Stored credentials file removed"
    fi
    
    # Clear GitHub CLI credentials
    if [ -d ~/.config/gh ]; then
        echo ""
        read -p "Clear GitHub CLI credentials too? (y/n): " clear_gh
        if [[ $clear_gh =~ ^[Yy]$ ]]; then
            rm -rf ~/.config/gh
            print_success "GitHub CLI credentials cleared"
        fi
    fi
    
    echo ""
    print_success "All credentials cleared!"
    print_info "You'll be prompted for credentials on your next Git operation"
}

# Function to check which account is authenticated
check_current_account() {
    echo ""
    print_info "=== Check Current GitHub Account ==="
    
    echo ""
    print_info "Attempting to identify authenticated account..."
    
    # Method 1: Check if GitHub CLI is installed and authenticated
    if command -v gh &> /dev/null; then
        echo ""
        print_info "Checking GitHub CLI authentication..."
        local gh_user=$(gh api user --jq .login 2>/dev/null)
        if [ -n "$gh_user" ]; then
            print_success "GitHub CLI authenticated as: $gh_user"
        else
            print_warning "GitHub CLI not authenticated"
        fi
    fi
    
    # Method 2: Check SSH authentication
    echo ""
    print_info "Checking SSH authentication..."
    local ssh_output=$(ssh -T git@github.com 2>&1)
    if echo "$ssh_output" | grep -q "successfully authenticated"; then
        local ssh_user=$(echo "$ssh_output" | grep -oP "Hi \K[^!]+")
        print_success "SSH authenticated as: $ssh_user"
    else
        print_warning "SSH not authenticated or not configured"
    fi
    
    # Method 3: Check stored HTTPS credentials
    echo ""
    print_info "Checking stored HTTPS credentials..."
    if [ -f ~/.git-credentials ]; then
        print_success "Credentials file exists at ~/.git-credentials"
        echo ""
        print_warning "Credentials file contains (showing format only):"
        # Show format but mask actual credentials
        local cred_count=$(grep -c "https://" ~/.git-credentials 2>/dev/null || echo "0")
        echo "  Found $cred_count credential(s) stored"
        
        # Extract username from credentials (if possible)
        if grep -q "github.com" ~/.git-credentials 2>/dev/null; then
            local github_user=$(grep "github.com" ~/.git-credentials | grep -oP "https://\K[^:@]+(?=[:@])" | head -1)
            if [ -n "$github_user" ]; then
                print_info "GitHub username in stored credentials: $github_user"
            fi
        fi
    else
        print_warning "No stored credentials file found"
    fi
    
    # Check Git config
    echo ""
    print_info "Git configuration:"
    local git_user=$(git config --global user.name 2>/dev/null)
    local git_email=$(git config --global user.email 2>/dev/null)
    [ -n "$git_user" ] && echo "  Username: $git_user"
    [ -n "$git_email" ] && echo "  Email: $git_email"
}

# Function to fix 403 authentication errors
fix_403_error() {
    echo ""
    print_info "=== Fix 403 Permission Denied Error ==="
    echo ""
    
    print_warning "403 errors typically occur when:"
    echo "  1. Wrong account credentials are cached"
    echo "  2. Account doesn't have permission to the repository"
    echo "  3. Repository URL uses HTTPS with wrong credentials"
    echo ""
    
    # Check current account
    check_current_account
    
    echo ""
    print_info "=== Solutions ==="
    echo ""
    echo "1) Clear all stored credentials and re-authenticate"
    echo "2) Switch to SSH authentication (recommended)"
    echo "3) Update remote URL to use correct account"
    echo "4) Manual credential fix (advanced)"
    echo "5) Back to main menu"
    echo ""
    read -p "Select a solution (1-5): " fix_choice
    
    case $fix_choice in
        1)
            clear_credentials
            echo ""
            print_info "Now try your Git operation again"
            print_info "You'll be prompted for your credentials"
            ;;
        2)
            echo ""
            print_info "Setting up SSH authentication..."
            setup_ssh_keys
            echo ""
            print_warning "Don't forget to update your remote URL to use SSH:"
            echo "  git remote set-url origin git@github.com:username/repository.git"
            ;;
        3)
            echo ""
            print_info "Current remote URLs:"
            git remote -v 2>/dev/null || print_warning "Not in a git repository"
            echo ""
            read -p "Enter the correct GitHub username: " correct_user
            read -p "Enter the repository name: " repo_name
            echo ""
            echo "Choose protocol:"
            echo "1) HTTPS: https://github.com/$correct_user/$repo_name.git"
            echo "2) SSH: git@github.com:$correct_user/$repo_name.git"
            read -p "Select protocol (1-2): " protocol_choice
            
            case $protocol_choice in
                1)
                    local new_url="https://github.com/$correct_user/$repo_name.git"
                    ;;
                2)
                    local new_url="git@github.com:$correct_user/$repo_name.git"
                    ;;
                *)
                    print_error "Invalid choice"
                    return
                    ;;
            esac
            
            echo ""
            print_info "Updating remote URL to: $new_url"
            if git remote set-url origin "$new_url" 2>/dev/null; then
                print_success "Remote URL updated successfully!"
                echo ""
                git remote -v
            else
                print_error "Failed to update remote URL. Are you in a git repository?"
            fi
            ;;
        4)
            echo ""
            print_warning "Manual credential fix:"
            echo ""
            echo "1. Edit ~/.git-credentials file:"
            echo "   nano ~/.git-credentials"
            echo ""
            echo "2. Update or add line in this format:"
            echo "   https://USERNAME:TOKEN@github.com"
            echo ""
            echo "3. For personal access token:"
            echo "   - Go to: https://github.com/settings/tokens"
            echo "   - Generate new token (classic)"
            echo "   - Use token as password"
            echo ""
            read -p "Press Enter to continue..."
            ;;
        5)
            return
            ;;
        *)
            print_error "Invalid choice"
            ;;
    esac
}

# Function to switch GitHub accounts
switch_account() {
    echo ""
    print_info "=== Switch GitHub Account ==="
    echo ""
    
    # Show current account
    check_current_account
    
    echo ""
    print_info "To switch accounts:"
    echo ""
    echo "1) Clear current credentials"
    echo "2) Configure new account in Git"
    echo "3) Set up authentication for new account"
    echo "4) Cancel"
    echo ""
    read -p "Select an option (1-4): " switch_choice
    
    case $switch_choice in
        1)
            clear_credentials
            print_success "Credentials cleared. Now configure your new account."
            ;;
        2)
            configure_git_user
            ;;
        3)
            echo ""
            echo "Choose authentication method:"
            echo "1) HTTPS with credential caching"
            echo "2) SSH key authentication"
            read -p "Select method (1-2): " auth_method
            
            case $auth_method in
                1)
                    clear_credentials
                    setup_https_credentials
                    ;;
                2)
                    setup_ssh_keys
                    ;;
                *)
                    print_error "Invalid choice"
                    ;;
            esac
            ;;
        4)
            return
            ;;
        *)
            print_error "Invalid choice"
            ;;
    esac
}

# Function to test Git configuration
test_git_config() {
    echo ""
    print_info "=== Testing Git Configuration ==="
    
    # Check user config
    local git_user=$(git config --global user.name 2>/dev/null)
    local git_email=$(git config --global user.email 2>/dev/null)
    
    if [ -n "$git_user" ] && [ -n "$git_email" ]; then
        print_success "Git user configuration is complete"
    else
        print_warning "Git user configuration is incomplete"
    fi
    
    # Check credential helper
    local credential_helper=$(git config --global credential.helper 2>/dev/null)
    if [ -n "$credential_helper" ]; then
        print_success "HTTPS credential helper is configured"
    else
        print_info "HTTPS credential helper not configured"
    fi
    
    # Check SSH keys
    if [ -f ~/.ssh/id_ed25519.pub ] || [ -f ~/.ssh/id_rsa.pub ]; then
        print_success "SSH keys are present"
    else
        print_info "No SSH keys found"
    fi
}

# Function to show help
show_help() {
    echo ""
    echo "Git Login Manager - Help"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "This script helps you configure Git authentication on Linux."
    echo ""
    echo "Available authentication methods:"
    echo ""
    echo "1. Git Configuration"
    echo "   - Sets your username and email"
    echo "   - Required for all Git operations"
    echo ""
    echo "2. HTTPS Credential Caching"
    echo "   - Stores your GitHub/GitLab credentials"
    echo "   - No need to enter password repeatedly"
    echo "   - Options: cache (memory) or store (file)"
    echo ""
    echo "3. SSH Key Authentication"
    echo "   - One-time setup, no passwords needed"
    echo "   - More secure than HTTPS"
    echo "   - Generates and configures SSH keys"
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
}

# Main menu
show_menu() {
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "          Git Login Manager - Main Menu"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    echo "1) Check current status (see what's configured)"
    echo "2) Configure Git user information (username & email)"
    echo "3) Setup HTTPS credential caching"
    echo "4) Setup SSH key authentication"
    echo "5) Remove SSH keys"
    echo "6) Test configuration"
    echo "7) Check which account is authenticated"
    echo "8) Clear stored credentials (fix wrong account)"
    echo "9) Fix 403 Permission Denied error"
    echo "10) Switch GitHub accounts"
    echo "11) Show help"
    echo "12) Exit"
    echo ""
}

# Main function
main() {
    clear
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo "          Git Login Manager"
    echo "          Simplify Git Authentication on Linux"
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    
    check_git_installed
    
    while true; do
        show_menu
        read -p "Select an option (1-12): " choice
        
        case $choice in
            1)
                check_git_config
                check_https_credentials
                check_ssh_keys
                ;;
            2)
                configure_git_user
                ;;
            3)
                setup_https_credentials
                ;;
            4)
                setup_ssh_keys
                ;;
            5)
                remove_ssh_keys
                ;;
            6)
                test_git_config
                ;;
            7)
                check_current_account
                ;;
            8)
                clear_credentials
                ;;
            9)
                fix_403_error
                ;;
            10)
                switch_account
                ;;
            11)
                show_help
                ;;
            12)
                echo ""
                print_success "Thank you for using Git Login Manager!"
                exit 0
                ;;
            *)
                print_error "Invalid option. Please select 1-12."
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Run main function
main
