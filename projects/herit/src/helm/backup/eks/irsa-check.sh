#!/bin/bash

echo "📦 [IRSA MAPPING STATUS - FAST MODE]"
echo "============================================="
echo -e "NAMESPACE\tSERVICE_ACCOUNT\tIAM_ROLE\n"

kubectl get sa --all-namespaces -o json | jq -r '
    .items[] | 
    select(.metadata.annotations."eks.amazonaws.com/role-arn" != null) | 
    [.metadata.namespace, .metadata.name, .metadata.annotations."eks.amazonaws.com/role-arn"] | 
    @tsv' | column -t

echo "============================================="
echo "✅ [IRSA Mapping Check Complete!]"

