#!/bin/sh

DEFAULT_ROLES_PATH=./roles ansible-playbook -i "wgr.tosha.ch," -u ubuntu --private-key=~/.ssh/wgr provision.yml