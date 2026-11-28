#!/bin/bash

#helm uninstall piggybank2-service -n piggybank2

#sleep 5

kubectl patch pvc piggybank2-service-logs-pvc -n piggybank2 -p '{"metadata":{"finalizers":null}}' --type=merge

kubectl patch pv efs-piggybank2-logs-pv -p '{"spec":{"claimRef": null}}'

kubectl patch pv pvc-3619f5a1-e433-4aef-9fb5-03afd17fc4af -p '{"metadata":{"finalizers":null}}' --type=merge
