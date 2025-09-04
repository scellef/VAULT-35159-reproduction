#!/usr/bin/env bash

ymlDir="./yml"
kubectl delete -f $ymlDir
helm uninstall vault
