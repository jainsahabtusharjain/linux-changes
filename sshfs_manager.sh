#!/bin/bash

# =============================================================================
# SSHFS MANAGER SCRIPT
# =============================================================================
# 
# WHAT THIS SCRIPT DOES:
# - Manages SSHFS connections to remote machines
# - Saves and recalls last used connection details
# - Safely unmounts connections by checking what's using them
# - Shows current mount status
#
# FEATURES:
# - Interactive connection setup
# - Last used values saved in ~/.sshfs_history
# - Safe unmounting with process checking
# - Current mount status display
# =============================================================================

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m' # No Color

# Configuration file for connection history
HISTORY_FILE="$HOME/.sshfs_history"
MAX_CONNECTIONS=10

# Arrays to store connection history
CONNECTION_HOSTS=()
CONNECTION_REMOTE_PATHS=()
CONNECTION_LOCAL_PATHS=()

# Function to print colored output
print_status() {
    echo -e "${GREEN}✅ $1${NC}"
}

print_warning() {
    echo -e "${YELLOW}⚠️  $1${NC}"
}

print_error() {
    echo -e "${RED}❌ $1${NC}"
}

print_info() {
    echo -e "${BLUE}ℹ️  $1${NC}"
}

print_header() {
    echo -e "${CYAN}$1${NC}"
}

# Function to load connection history
load_connections() {
    CONNECTION_HOSTS=()
    CONNECTION_REMOTE_PATHS=()
    CONNECTION_LOCAL_PATHS=()
    
    if [[ -f "$HISTORY_FILE" ]]; then
        local count=0
        while IFS='|' read -r host remote_path local_path; do
            # Skip empty lines and comments
            if [[ -n "$host" && ! "$host" =~ ^# ]]; then
                CONNECTION_HOSTS+=("$host")
                CONNECTION_REMOTE_PATHS+=("$remote_path")
                CONNECTION_LOCAL_PATHS+=("$local_path")
                count=$((count + 1))
            fi
        done < "$HISTORY_FILE"
        
        if [[ $count -gt 0 ]]; then
            print_info "Loaded $count previous connections from $HISTORY_FILE"
        fi
    fi
}

# Function to save a new connection (maintains only last 10)
save_connection() {
    local host="$1"
    local remote_path="$2"
    local local_path="$3"
    
    # Remove any existing connection with the same details
    local temp_hosts=()
    local temp_remote_paths=()
    local temp_local_paths=()
    
    for i in "${!CONNECTION_HOSTS[@]}"; do
        if [[ "${CONNECTION_HOSTS[$i]}" != "$host" || "${CONNECTION_REMOTE_PATHS[$i]}" != "$remote_path" || "${CONNECTION_LOCAL_PATHS[$i]}" != "$local_path" ]]; then
            temp_hosts+=("${CONNECTION_HOSTS[$i]}")
            temp_remote_paths+=("${CONNECTION_REMOTE_PATHS[$i]}")
            temp_local_paths+=("${CONNECTION_LOCAL_PATHS[$i]}")
        fi
    done
    
    # Add the new connection at the beginning
    CONNECTION_HOSTS=("$host" "${temp_hosts[@]}")
    CONNECTION_REMOTE_PATHS=("$remote_path" "${temp_remote_paths[@]}")
    CONNECTION_LOCAL_PATHS=("$local_path" "${temp_local_paths[@]}")
    
    # Keep only the last MAX_CONNECTIONS
    if [[ ${#CONNECTION_HOSTS[@]} -gt $MAX_CONNECTIONS ]]; then
        CONNECTION_HOSTS=("${CONNECTION_HOSTS[@]:0:$MAX_CONNECTIONS}")
        CONNECTION_REMOTE_PATHS=("${CONNECTION_REMOTE_PATHS[@]:0:$MAX_CONNECTIONS}")
        CONNECTION_LOCAL_PATHS=("${CONNECTION_LOCAL_PATHS[@]:0:$MAX_CONNECTIONS}")
    fi
    
    # Save to file
    {
        echo "# SSHFS Manager - Connection History (Last $MAX_CONNECTIONS connections)"
        for i in "${!CONNECTION_HOSTS[@]}"; do
            echo "${CONNECTION_HOSTS[$i]}|${CONNECTION_REMOTE_PATHS[$i]}|${CONNECTION_LOCAL_PATHS[$i]}"
        done
    } > "$HISTORY_FILE"
    
    print_status "Saved connection details for future use"
}

# Function to show connection selection menu
show_connection_menu() {
    if [[ ${#CONNECTION_HOSTS[@]} -eq 0 ]]; then
        return 1
    fi
    
    echo ""
    print_header "📋 Previous Connections:"
    echo ""
    
    for i in "${!CONNECTION_HOSTS[@]}"; do
        local num=$((i + 1))
        echo -e "${CYAN}$num.${NC} ${GREEN}${CONNECTION_HOSTS[$i]}${NC}"
        echo -e "     ${BLUE}📁 Remote: ${CONNECTION_REMOTE_PATHS[$i]}${NC}"
        echo -e "     ${YELLOW}📂 Local:  ${CONNECTION_LOCAL_PATHS[$i]}${NC}"
        echo ""
    done
    
    local new_option=$((${#CONNECTION_HOSTS[@]} + 1))
    echo -e "${CYAN}$new_option.${NC} ${GREEN}Create new connection${NC}"
    echo ""
    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
    echo ""
    
    return 0
}

# Function to get host selection from user
get_host_selection() {
    # Get total count of hosts from SSH config
    local total_hosts=$(grep -c "^Host " ~/.ssh/config 2>/dev/null || echo "0")
    
    if [[ $total_hosts -gt 0 ]]; then
        while true; do
            read -p "Enter host number (1-$total_hosts) or hostname/IP: " choice
            
            if [[ "$choice" =~ ^[0-9]+$ ]]; then
                # User entered a number
                if [[ $choice -ge 1 && $choice -le $total_hosts ]]; then
                    # Valid number - get the host from config
                    local selected_host=$(grep "^Host " ~/.ssh/config | sed -n "${choice}p" | sed 's/^Host //')
                    echo "$selected_host"
                    return 0
                else
                    # Invalid number - show error and ask again
                    print_error "Invalid host number. Please enter a number between 1 and $total_hosts, or type a custom hostname/IP."
                    echo ""
                    continue
                fi
            else
                # User entered custom hostname/IP
                echo "$choice"
                return 0
            fi
        done
    else
        # No hosts found in config, ask for direct input
        read -p "Enter host (hostname/IP or SSH alias): " choice
        echo "$choice"
    fi
}

# Function to check if SSHFS is available
check_sshfs() {
    if ! command -v sshfs &> /dev/null; then
        print_error "SSHFS is not installed. Please install it first:"
        echo "  Ubuntu/Debian: sudo apt install sshfs"
        echo "  CentOS/RHEL: sudo yum install fuse-sshfs"
        exit 1
    fi
}

# Function to check current SSHFS mounts
show_current_mounts() {
    print_header "Current SSHFS Mounts:"
    echo ""
    
    if mount | grep -q sshfs; then
        print_info "Found the following SSHFS connections:"
        echo ""
        mount | grep sshfs | while read -r line; do
            echo -e "${GREEN}$line${NC}"
        done
        echo ""
        print_info "Total SSHFS mounts: $(mount | grep -c sshfs)"
    else
        print_warning "No SSHFS mounts found"
    fi
    echo ""
}

# Function to check what's using a mount point (for information only)
check_mount_usage() {
    local mount_point="$1"
    
    if [[ ! -d "$mount_point" ]]; then
        print_error "Mount point $mount_point does not exist"
        return 1
    fi
    
    print_header "🔍 Checking Mount Point Usage: $mount_point"
    echo ""
    
    if lsof "$mount_point" 2>/dev/null | grep -q .; then
        print_info "📋 The following processes are using this mount point:"
        echo ""
        print_info "📋 Detailed process information (lsof output):"
        echo ""
        
        # Show the full lsof output like the user's example
        lsof "$mount_point" 2>/dev/null | while read -r line; do
            if [[ "$line" =~ ^COMMAND ]]; then
                # Header line - show with emphasis
                echo -e "${CYAN}$line${NC}"
            elif [[ "$line" =~ ^lsof.*WARNING ]]; then
                # Warning lines - show in yellow
                echo -e "${YELLOW}$line${NC}"
            else
                # Process lines - show normally (this was missing!)
                echo "  $line"
            fi
        done
        
        echo ""
        print_info "📋 Common processes that might be using it:"
        echo "  - File managers (Nautilus, Thunar, etc.)"
        echo "  - Terminal windows with current directory set to this path"
        echo "  - Code editors (Cursor, VS Code, etc.) with this directory open"
        echo "  - Applications that have files open from this directory"
        echo ""
    else
        print_status "✅ No processes are using this mount point"
        print_info "📋 This mount point is currently free"
        echo ""
    fi
}

# Function to safely unmount SSHFS (for command-line usage)
unmount_sshfs() {
    local mount_point="$1"
    
    print_header "Unmounting SSHFS Connection"
    echo ""
    
    if [[ ! -d "$mount_point" ]]; then
        print_error "Mount point $mount_point does not exist"
        return 1
    fi
    
    # Check if it's actually an SSHFS mount
    if ! mount | grep -q "$mount_point.*sshfs"; then
        print_error "$mount_point is not an SSHFS mount"
        return 1
    fi
    
    # Check what's using it
    if ! check_mount_usage "$mount_point"; then
        print_warning "Cannot unmount while processes are using it"
        echo ""
        print_info "Please close all applications using this directory first:"
        echo "  - Close file managers"
        echo "  - Close terminal windows in this directory"
        echo "  - Close editors (like Cursor, VS Code) that have this directory open"
        echo ""
        read -p "Press Enter when you've closed all applications, or 'q' to quit: " choice
        if [[ "$choice" == "q" ]]; then
            return 1
        fi
        
        # Check again
        if ! check_mount_usage "$mount_point"; then
            print_error "Still cannot unmount. Please close all applications first."
            return 1
        fi
    fi
    
    # Try to unmount
    print_info "Attempting to unmount $mount_point..."
    if sudo umount "$mount_point"; then
        print_status "Successfully unmounted $mount_point"
        return 0
    else
        print_error "Failed to unmount $mount_point"
        return 1
    fi
}

# Function to mount SSHFS
mount_sshfs() {
    print_header "🔌 Setting Up SSHFS Connection"
    echo ""
    
    # # Show current network and host information {but for the correct status we need to give the correct robot name which could be shows when we connected to the robot wifi}
    #     print_info "🌐 Current Network Information:"
    # echo ""
    
    # # Check if connected to robot WiFi
    # local wifi_info=""
    # if iwconfig 2>/dev/null | grep -q "xavier-nx\|robot\|xavier"; then
    #     wifi_info="✅ Connected to robot WiFi (xavier-nx)"
    # else
    #     wifi_info="❌ Not connected to robot WiFi"
    # fi
    
    # echo "  $wifi_info"
    # Show current SSH config information with numbered hosts
    local ssh_config="$HOME/.ssh/config"
    if [[ -f "$ssh_config" ]]; then
        print_info "📋 SSH Configuration Found:"
        echo ""
        
        # Count and display hosts with numbers
        local total_hosts=$(grep -c "^Host " "$ssh_config" 2>/dev/null || echo "0")
        
        if [[ $total_hosts -gt 0 ]]; then
            print_info "Available hosts ($total_hosts total):"
            echo ""
            grep "^Host " "$ssh_config" | nl -v1 | while read -r num host; do
                local hostname=$(echo "$host" | sed 's/^Host //')
                echo -e "  ${CYAN}$num.${NC} ${GREEN}$hostname${NC}"
            done
            echo ""
        else
            print_warning "No valid hosts found in SSH config"
            echo ""
        fi
    else
        print_warning "⚠️  No SSH config file found at $ssh_config"
        echo ""
    fi
    
    # Test SSH connection first before asking for details
    print_info "🔍 Testing SSH Connection First..."
    echo ""
    
    # Show connection selection menu if previous connections exist
    local host=""
    local remote_path=""
    local local_path=""
    
    if show_connection_menu; then
        local max_option=$((${#CONNECTION_HOSTS[@]} + 1))
        print_info "Select a previous connection or create a new one:"
        echo ""
        read -p "Enter your choice (1-$max_option): " choice
        
        if [[ "$choice" =~ ^[0-9]+$ ]] && [[ $choice -ge 1 && $choice -le ${#CONNECTION_HOSTS[@]} ]]; then
            # User selected a previous connection
            local selected_idx=$((choice - 1))
            host="${CONNECTION_HOSTS[$selected_idx]}"
            remote_path="${CONNECTION_REMOTE_PATHS[$selected_idx]}"
            local_path="${CONNECTION_LOCAL_PATHS[$selected_idx]}"
            
            print_status "✅ Selected previous connection:"
            echo -e "  ${GREEN}Host:${NC} $host"
            echo -e "  ${BLUE}Remote:${NC} $remote_path"
            echo -e "  ${YELLOW}Local:${NC} $local_path"
            echo ""
            
            # Ask if user wants to modify any values
            read -p "Use these values as-is? (y/n) [y]: " use_as_is
            use_as_is="${use_as_is:-y}"
            
            if [[ "$use_as_is" != "y" ]]; then
                # Allow modification of individual values
                echo ""
                print_info "Modify connection details:"
                echo ""
                
                read -p "Host [$host]: " new_host
                host="${new_host:-$host}"
                
                read -p "Remote path [$remote_path]: " new_remote_path
                remote_path="${new_remote_path:-$remote_path}"
                
                read -p "Local mount point [$local_path]: " new_local_path
                local_path="${new_local_path:-$local_path}"
            fi
        elif [[ "$choice" =~ ^[0-9]+$ ]] && [[ $choice -eq $max_option ]]; then
            # User chose to create new connection
            print_info "Creating new connection..."
            echo ""
            host=$(get_host_selection)
        else
            print_error "Invalid selection. Creating new connection..."
            echo ""
            host=$(get_host_selection)
        fi
    else
        # No previous connections, create new one
        host=$(get_host_selection)
    fi
    
    if [[ -z "$host" ]]; then
        print_error "Host cannot be empty"
        return 1
    fi
    
    # Test SSH connection
    print_info "Testing SSH connection to $host..."
    echo ""
    
    local ssh_test_result=""
    if ssh -o ConnectTimeout=10 "$host" "echo 'SSH connection successful'" 2>&1; then
        ssh_test_result="success"
        print_status "✅ SSH connection test successful!"
    else
        ssh_test_result="failed"
        print_error "❌ SSH connection test failed!"
        echo ""
        print_info "🔧 Troubleshooting SSH connection:"
        echo "  1. Check if the host is reachable: ping $host"
        echo "  2. Verify SSH service is running on the remote machine"
        echo "  3. Check your SSH config file (~/.ssh/config)"
        echo "  4. Ensure you have the correct username and authentication"
        echo "  5. If using key-based auth, check your SSH keys"
        echo ""
        print_warning "Common issues:"
        echo "  - Wrong IP address or hostname"
        echo "  - SSH service not running on remote machine"
        echo "  - Firewall blocking SSH (port 22)"
        echo "  - Wrong username in SSH config"
        echo "  - SSH key not properly configured"
        echo ""
        read -p "Do you want to continue anyway? (y/n) [n]: " choice
        choice="${choice:-n}"
        if [[ "$choice" != "y" ]]; then
            print_info "Aborting SSHFS setup. Please fix SSH connection first."
            return 1
        fi
        print_warning "Continuing with failed SSH connection test..."
    fi
    
    echo ""
    print_info "📁 Setting up mount details..."
    echo ""
    
    # Get remote path (if not already set from previous connection)
    if [[ -z "$remote_path" ]]; then
        read -p "Remote path: " remote_path
    fi
    
    if [[ -z "$remote_path" ]]; then
        print_error "Remote path cannot be empty"
        return 1
    fi
    
    # Get local mount point (if not already set from previous connection)
    if [[ -z "$local_path" ]]; then
        read -p "Local mount point: " local_path
    fi
    
    if [[ -z "$local_path" ]]; then
        print_error "Local mount point cannot be empty"
        return 1
    fi
    
    # Create local directory if it doesn't exist
    if [[ ! -d "$local_path" ]]; then
        print_info "Creating local directory: $local_path"
        mkdir -p "$local_path"
    fi
    
    # Check if local path is already mounted
    if mount | grep -q "$local_path.*sshfs"; then
        print_warning "⚠️  $local_path is already mounted"
        read -p "Do you want to unmount it first? (y/n) [n]: " choice
        choice="${choice:-n}"
        if [[ "$choice" == "y" ]]; then
            unmount_sshfs "$local_path"
        else
            print_info "Aborting mount operation"
            return 1
        fi
    fi
    
    # Attempt to mount
    print_info "Mounting $host:$remote_path to $local_path..."
    if sshfs "$host:$remote_path" "$local_path"; then
        print_status "🎉 SSHFS mount successful!"
        save_connection "$host" "$remote_path" "$local_path"
        
        # Show the new mount
        echo ""
        print_header "Current SSHFS Mounts:"
        mount | grep "$local_path.*sshfs"
        return 0
    else
        print_error "❌ SSHFS mount failed"
        return 1
    fi
}

# Function to show main menu
show_menu() {
    clear
    print_header "SSHFS Manager"
    echo ""
    
    # Show current connections at the top if they exist
    if mount | grep -q sshfs; then
        print_info "🔗 Current Active SSHFS Connections:"
        echo ""
        mount | grep sshfs | while read -r line; do
            local mount_path=$(echo "$line" | awk '{print $3}')
            local remote_info=$(echo "$line" | awk '{print $1}')
            echo -e "  ${GREEN}📁 $mount_path${NC}"
            echo -e "     ${CYAN}🌐 Remote: $remote_info${NC}"
            echo ""
        done
        print_info "Total active connections: $(mount | grep -c sshfs)"
        echo ""
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""
    else
        print_warning "No active SSHFS connections found"
        echo ""
    fi
    
    echo "1. Mount SSHFS connection"
    echo "2. Unmount SSHFS connection"
    echo "3. Show current mounts"
    echo "4. Check mount usage"
    echo "5. Exit"
    echo ""
}

# Function to get mount point from user
get_mount_point() {
    local mount_point
    
    if mount | grep -q sshfs; then
        echo ""
        print_header "🔍 Select SSHFS Connection"
        echo ""
        
        # Store mount info in arrays to avoid subshell issues
        local mount_paths=()
        local remote_infos=()
        local count=0
        
        while IFS= read -r line; do
            count=$((count + 1))
            mount_paths+=("$(echo "$line" | awk '{print $3}')")
            remote_infos+=("$(echo "$line" | awk '{print $1}')")
        done < <(mount | grep sshfs)
        
        # Display the numbered list
        for i in $(seq 1 $count); do
            local idx=$((i - 1))
            echo -e "${CYAN}$i.${NC} ${GREEN}📁 ${mount_paths[$idx]}${NC}"
            echo -e "     ${BLUE}🌐 Remote: ${remote_infos[$idx]}${NC}"
            echo ""
        done
        
        echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
        echo ""
        print_info "📋 How to select a mount point:"
        echo ""
        echo -e "  ${YELLOW}Option 1:${NC} Enter the number (1, 2, 3, etc.) from the list above"
        echo -e "  ${YELLOW}Option 2:${NC} Type the full mount path (e.g., /home/otto_cs_03/xavier-remote)"
        echo ""
        read -p "Select mount point (enter number or path): " choice
        
        if [[ "$choice" =~ ^[0-9]+$ ]]; then
            # User selected a number
            local selected_idx=$((choice - 1))
            if [[ $selected_idx -ge 0 && $selected_idx -lt $count ]]; then
                mount_point="${mount_paths[$selected_idx]}"
                print_status "✅ Selected mount point: $mount_point"
            else
                print_error "❌ Invalid selection number: $choice"
                print_info "Please select a number between 1 and $count"
                return 1
            fi
        else
            # User entered full path
            mount_point="$choice"
            # Verify it's actually a mounted SSHFS path
            if ! mount | grep -q "$mount_point.*sshfs"; then
                print_error "❌ Path '$mount_point' is not a mounted SSHFS directory"
                print_info "Available mount points:"
                for i in $(seq 1 $count); do
                    local idx=$((i - 1))
                    echo "  - ${mount_paths[$idx]}"
                done
                return 1
            fi
            print_status "✅ Valid mount point: $mount_point"
        fi
    else
        print_warning "❌ No SSHFS mounts found"
        return 1
    fi
    
    echo "$mount_point"
}

# Main script logic
main() {
    # Check if SSHFS is available
    check_sshfs
    
    # Load connection history
    load_connections
    
    while true; do
        show_menu
        read -p "Select an option (1-5): " choice
        
        case $choice in
            1)
                mount_sshfs
                ;;
            2)
                print_header "🔌 Unmount SSHFS Connection"
                echo ""
                # Check if there are any mounts to unmount
                if ! mount | grep -q sshfs; then
                    print_warning "❌ No SSHFS mounts found to unmount"
                    echo ""
                    read -p "Press Enter to continue..."
                    continue
                fi
                
                # Show available mounts and get selection
                echo ""
                print_header "🔍 Available SSHFS Connections to Unmount"
                echo ""
                
                # Store mount info in arrays - avoid subshell issues
                local mount_paths=()
                local remote_infos=()
                local count=0
                
                # Use process substitution to avoid subshell variable scope issues
                while IFS= read -r line; do
                    count=$((count + 1))
                    local mount_path=$(echo "$line" | awk '{print $3}')
                    local remote_info=$(echo "$line" | awk '{print $1}')
                    mount_paths+=("$mount_path")
                    remote_infos+=("$remote_info")
                done < <(mount | grep sshfs)
                
                # Handle single vs multiple connections differently
                if [[ $count -eq 1 ]]; then
                    # Single connection - simple confirmation
                    local mount_path="${mount_paths[0]}"
                    local remote_info="${remote_infos[0]}"
                    
                    echo -e "${GREEN}📁 Mount Point:${NC} $mount_path"
                    echo -e "${CYAN}🌐 Remote:${NC} $remote_info"
                    echo ""
                    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                    echo ""
                    read -p "Do you want to unmount this connection? (y/n) [y]: " choice
                    choice="${choice:-y}"  # Default to 'y' if empty
                    
                    if [[ "$choice" == "y" || "$choice" == "Y" ]]; then
                        mount_point="$mount_path"
                        print_status "✅ Selected mount point: $mount_point"
                    else
                        print_info "Unmount cancelled"
                        echo ""
                        read -p "Press Enter to continue..."
                        continue
                    fi
                else
                    # Multiple connections - show numbered list
                    for i in $(seq 1 $count); do
                        local idx=$((i - 1))
                        echo -e "${CYAN}$i.${NC} ${GREEN}📁 ${mount_paths[$idx]}${NC}"
                        echo -e "     ${BLUE}🌐 Remote: ${remote_infos[$idx]}${NC}"
                        echo ""
                    done
                    
                    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                    echo ""
                    print_info "📋 Select which connection to unmount:"
                    echo ""
                    read -p "Enter the number (1-$count) or type the full mount path: " choice
                    
                    if [[ "$choice" =~ ^[0-9]+$ ]]; then
                        # User selected a number
                        local selected_idx=$((choice - 1))
                        if [[ $selected_idx -ge 0 && $selected_idx -lt $count ]]; then
                            mount_point="${mount_paths[$selected_idx]}"
                            print_status "✅ Selected mount point: $mount_point"
                        else
                            print_error "❌ Invalid selection number: $choice"
                            print_info "Please select a number between 1 and $count"
                            echo ""
                            read -p "Press Enter to continue..."
                            continue
                        fi
                    else
                        # User entered full path
                        mount_point="$choice"
                        # Verify it's actually a mounted SSHFS path
                        if ! mount | grep -q "$mount_point.*sshfs"; then
                            print_error "❌ Path '$mount_point' is not a mounted SSHFS directory"
                            print_info "Available mount points:"
                            for i in $(seq 1 $count); do
                                local idx=$((i - 1))
                                echo "  - ${mount_paths[$idx]}"
                            done
                            echo ""
                            read -p "Press Enter to continue..."
                            continue
                        fi
                        print_status "✅ Valid mount point: $mount_point"
                    fi
                fi
                
                # Now unmount the selected mount point with smart handling
                if [[ -n "$mount_point" ]]; then
                    print_header "🔌 Smart Unmount Process"
                    echo ""
                    
                    # First check what's using the mount point
                    print_info "🔍 Checking what's using this mount point..."
                    echo ""
                    
                    if lsof "$mount_point" 2>/dev/null | grep -q .; then
                        print_warning "⚠️  Cannot unmount - processes are using this directory:"
                        echo ""
                        
                        # Show the detailed usage
                        print_info "📋 Detailed process information:"
                        echo ""
                        lsof "$mount_point" 2>/dev/null | while read -r line; do
                            if [[ "$line" =~ ^COMMAND ]]; then
                                echo -e "${CYAN}$line${NC}"
                            elif [[ "$line" =~ ^lsof.*WARNING ]]; then
                                echo -e "${YELLOW}$line${NC}"
                            else
                                echo "  $line"
                            fi
                        done
                        
                        echo ""
                        print_warning "⚠️  You need to close these applications first:"
                        echo "  - File managers (Nautilus, Thunar, etc.)"
                        echo "  - Terminal windows with current directory set to this path"
                        echo "  - Code editors (Cursor, VS Code, etc.) with this directory open"
                        echo "  - Applications that have files open from this directory"
                        echo ""
                        
                        echo ""
                        print_info "📋 Choose how to handle applications:"
                        echo "  1. Close all applications automatically"
                        echo "  2. Close applications manually (I'll wait for you)"
                        echo "  3. Cancel unmount"
                        echo ""
                        read -p "Select option (1-3): " close_choice
                        
                        if [[ "$close_choice" == "1" ]]; then
                            print_info "🔄 Closing applications that are using this mount point..."
                            echo ""
                            
                            # Get list of processes using the mount point
                            local processes_to_close=()
                            while IFS= read -r line; do
                                if [[ "$line" =~ ^[[:space:]]*([a-zA-Z0-9_-]+)[[:space:]]+([0-9]+) ]]; then
                                    local process_name="${BASH_REMATCH[1]}"
                                    local process_pid="${BASH_REMATCH[2]}"
                                    
                                    # Skip system processes that shouldn't be killed
                                    if [[ "$process_name" != "gvfs-udis" && "$process_name" != "systemd" ]]; then
                                        processes_to_close+=("$process_pid:$process_name")
                                    fi
                                fi
                            done < <(lsof "$mount_point" 2>/dev/null | grep -v "^COMMAND")
                            
                            if [[ ${#processes_to_close[@]} -gt 0 ]]; then
                                print_info "📋 Closing the following processes:"
                                for process in "${processes_to_close[@]}"; do
                                    local pid="${process%:*}"
                                    local name="${process#*:}"
                                    echo "  - $name (PID: $pid)"
                                done
                                echo ""
                                
                                # Close each process
                                for process in "${processes_to_close[@]}"; do
                                    local pid="${process%:*}"
                                    local name="${process#*:}"
                                    
                                    print_info "🔄 Closing $name (PID: $pid)..."
                                    if kill "$pid" 2>/dev/null; then
                                        print_status "✅ Closed $name"
                                    else
                                        print_warning "⚠️  Could not close $name (may need manual closing)"
                                    fi
                                done
                                
                                # Wait a moment for processes to close
                                sleep 2
                                
                                # Check if mount point is now free
                                if ! lsof "$mount_point" 2>/dev/null | grep -q .; then
                                    print_status "✅ All applications closed successfully!"
                                    echo ""
                                    
                                    # Now try to unmount
                                    print_info "🔄 Attempting to unmount..."
                                    if sudo umount "$mount_point"; then
                                        print_status "✅ Successfully unmounted $mount_point"
                                        
                                        # Verify unmount was successful
                                        if ! mount | grep -q "$mount_point.*sshfs"; then
                                            print_status "✅ Verification: Mount point successfully removed"
                                        else
                                            print_warning "⚠️  Verification failed: Mount point still appears to be mounted"
                                        fi
                                    else
                                        print_error "❌ Failed to unmount $mount_point"
                                        print_info "You may need to force unmount or check for remaining processes"
                                    fi
                                else
                                    print_warning "⚠️  Some applications are still using the mount point"
                                    print_info "You may need to close them manually:"
                                    lsof "$mount_point" 2>/dev/null | grep -v "^COMMAND" | while read -r line; do
                                        echo "  - $line"
                                    done
                                fi
                            else
                                print_info "🔄 No user applications to close, attempting unmount..."
                                if sudo umount "$mount_point"; then
                                    print_status "✅ Successfully unmounted $mount_point"
                                    
                                    # Verify unmount was successful
                                    if ! mount | grep -q "$mount_point.*sshfs"; then
                                        print_status "✅ Verification: Mount point successfully removed"
                                    else
                                        print_warning "⚠️  Verification failed: Mount point still appears to be mounted"
                                    fi
                                else
                                    print_error "❌ Failed to unmount $mount_point"
                                fi
                            fi
                        elif [[ "$close_choice" == "2" ]]; then
                            print_info "🔄 Manual closing mode - I'll wait for you to close applications"
                            echo ""
                            print_warning "⚠️  Please close these applications manually:"
                            echo "  - File managers (Nautilus, Thunar, etc.)"
                            echo "  - Terminal windows with current directory set to this path"
                            echo "  - Code editors (Cursor, VS Code, etc.) with this directory open"
                            echo "  - Applications that have files open from this directory"
                            echo ""
                            
                            read -p "Press Enter when you've closed all applications, or 'c' to cancel: " manual_choice
                            if [[ "$manual_choice" == "c" ]]; then
                                print_info "Unmount cancelled"
                            else
                                print_info "🔄 Checking if mount point is now free..."
                                echo ""
                                
                                # Wait a moment for processes to close
                                sleep 2
                                
                                # Check if mount point is now free
                                if ! lsof "$mount_point" 2>/dev/null | grep -q .; then
                                    print_status "✅ All applications closed successfully!"
                                    echo ""
                                    
                                    # Now try to unmount
                                    print_info "🔄 Attempting to unmount..."
                                    if sudo umount "$mount_point"; then
                                        print_status "✅ Successfully unmounted $mount_point"
                                        
                                        # Verify unmount was successful
                                        if ! mount | grep -q "$mount_point.*sshfs"; then
                                            print_status "✅ Verification: Mount point successfully removed"
                                        else
                                            print_warning "⚠️  Verification failed: Mount point still appears to be mounted"
                                        fi
                                    else
                                        print_error "❌ Failed to unmount $mount_point"
                                        print_info "You may need to force unmount or check for remaining processes"
                                    fi
                                else
                                    print_warning "⚠️  Some applications are still using the mount point"
                                    print_info "You may need to close them manually:"
                                    lsof "$mount_point" 2>/dev/null | grep -v "^COMMAND" | while read -r line; do
                                        echo "  - $line"
                                    done
                                    echo ""
                                    print_info "Unmount cancelled - please close all applications first"
                                fi
                            fi
                        else
                            print_info "Unmount cancelled"
                        fi
                    else
                        print_status "✅ No processes are using this mount point - safe to unmount"
                        echo ""
                        
                        # Try to unmount
                        if sudo umount "$mount_point"; then
                            print_status "✅ Successfully unmounted $mount_point"
                            
                            # Verify unmount was successful
                            if ! mount | grep -q "$mount_point.*sshfs"; then
                                print_status "✅ Verification: Mount point successfully removed"
                            else
                                print_warning "⚠️  Verification failed: Mount point still appears to be mounted"
                            fi
                        else
                            print_error "❌ Failed to unmount $mount_point"
                        fi
                    fi
                fi
                ;;
            3)
                show_current_mounts
                ;;
            4)
                print_header "🔍 Check Mount Point Usage"
                echo ""
                # Check if there are any mounts to check
                if ! mount | grep -q sshfs; then
                    print_warning "❌ No SSHFS mounts found to check"
                    echo ""
                    read -p "Press Enter to continue..."
                    continue
                fi
                
                # Show available mounts and get selection
                echo ""
                print_header "📋 Available SSHFS Connections to Check"
                echo ""
                
                # Store mount info in arrays - avoid subshell issues
                local mount_paths=()
                local remote_infos=()
                local count=0
                
                # Use process substitution to avoid subshell variable scope issues
                while IFS= read -r line; do
                    count=$((count + 1))
                    local mount_path=$(echo "$line" | awk '{print $3}')
                    local remote_info=$(echo "$line" | awk '{print $1}')
                    mount_paths+=("$mount_path")
                    remote_infos+=("$remote_info")
                done < <(mount | grep sshfs)
                
                # Handle single vs multiple connections for option 4
                if [[ $count -eq 1 ]]; then
                    # Single connection - automatically select it
                    mount_point="${mount_paths[0]}"
                    print_status "✅ Automatically selected: $mount_point"
                else
                    # Multiple connections - show numbered list and let user select
                    for i in $(seq 1 $count); do
                        local idx=$((i - 1))
                        echo -e "${CYAN}$i.${NC} ${GREEN}📁 ${mount_paths[$idx]}${NC}"
                        echo -e "     ${BLUE}🌐 Remote: ${remote_infos[$idx]}${NC}"
                        echo ""
                    done
                    
                    echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
                    echo ""
                    print_info "📋 Select which connection to check:"
                    echo ""
                    read -p "Enter the number (1-$count) or type the full mount path: " choice
                    
                    if [[ "$choice" =~ ^[0-9]+$ ]]; then
                        # User selected a number
                        local selected_idx=$((choice - 1))
                        if [[ $selected_idx -ge 0 && $selected_idx -lt $count ]]; then
                            mount_point="${mount_paths[$selected_idx]}"
                            print_status "✅ Selected mount point: $mount_point"
                        else
                            print_error "❌ Invalid selection number: $choice"
                            print_info "Please select a number between 1 and $count"
                            echo ""
                            read -p "Press Enter to continue..."
                            continue
                        fi
                    else
                        # User entered full path
                        mount_point="$choice"
                        # Verify it's actually a mounted SSHFS path
                        if ! mount | grep -q "$mount_point.*sshfs"; then
                            print_error "❌ Path '$mount_point' is not a mounted SSHFS directory"
                            print_info "Available mount points:"
                            for i in $(seq 1 $count); do
                                local idx=$((i - 1))
                                echo "  - ${mount_paths[$idx]}"
                            done
                            echo ""
                            read -p "Press Enter to continue..."
                            continue
                        fi
                        print_status "✅ Valid mount point: $mount_point"
                    fi
                fi
                
                # Now check the selected mount point
                if [[ -n "$mount_point" ]]; then
                    check_mount_usage "$mount_point"
                fi
                ;;
            5)
                print_info "Goodbye!"
                exit 0
                ;;
            *)
                print_error "Invalid option. Please select 1-5."
                ;;
        esac
        
        echo ""
        read -p "Press Enter to continue..."
    done
}

# Check if script is run with arguments
if [[ $# -gt 0 ]]; then
    case "$1" in
        mount)
            mount_sshfs
            ;;
        unmount)
            if [[ -n "$2" ]]; then
                unmount_sshfs "$2"
            else
                mount_point=$(get_mount_point)
                if [[ -n "$mount_point" ]]; then
                    unmount_sshfs "$mount_point"
                fi
            fi
            ;;
        status)
            show_current_mounts
            ;;
        usage)
            if [[ -n "$2" ]]; then
                check_mount_usage "$2"
            else
                mount_point=$(get_mount_point)
                if [[ -n "$mount_point" ]]; then
                    check_mount_usage "$mount_point"
                fi
            fi
            ;;
        *)
            echo "Usage: $0 [mount|unmount|status|usage] [mount_point]"
            echo ""
            echo "Commands:"
            echo "  mount     - Interactive SSHFS mount setup"
            echo "  unmount   - Unmount SSHFS connection"
            echo "  status    - Show current SSHFS mounts"
            echo "  usage     - Check what's using a mount point"
            echo ""
            echo "Examples:"
            echo "  $0 mount"
            echo "  $0 unmount /home/user/remote"
            echo "  $0 status"
            echo "  $0 usage /home/user/remote"
            exit 1
            ;;
    esac
else
    # Run interactive mode
    main
fi
