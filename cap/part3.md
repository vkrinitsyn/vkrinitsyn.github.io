# Part 3. Security: LABAC

*[the part page and its annotation](p3/00-part.md) &middot; [the book index](book.md) &middot; [Русский](ru/part3.md)*

## Contents

| | Chapter | Text | Examples | Figures | Sources | RU |
|---|---|---|---|---|---|---|
| 3.01 | [A threat model for a multi-writer cluster](p3/01-a-threat-model-for-a-multi-writer-cluster.md) | full | 5/2/5 | 4/4 | yes | yes |
| 3.02 | [The chain of protection](p3/02-the-chain-of-protection.md) | full | 5/2/5 | 4/4 | yes | yes |
| 3.03 | [Master key against node key](p3/03-master-key-against-node-key.md) | full | 7/3/7 | 4/4 | yes | yes |
| 3.04 | [Admission, mutual TLS and the cluster's own CA](p3/04-admission-mutual-tls-and-the-clusters-own-ca.md) | full | 10/6/10 | 4/4 | yes | yes |
| 3.05 | [SecretKV on the etcd KV](p3/05-secretkv-on-the-etcd-kv.md) | full | 9/2/9 | 4/4 | yes | yes |
| 3.06 | [Identity: `signon`](p3/06-identity-signon.md) | full | 5/3/5 | 4/4 | yes | yes |
| 3.07 | [Authentication for machines](p3/07-authentication-for-machines.md) | full | 3/1/3 | 3/3 | yes | yes |
| 3.08 | [SSO: OAuth2, SAML and the broker](p3/08-sso-oauth2-saml-and-the-broker.md) | full | 5/2/5 | 3/3 | yes | yes |
| 3.09 | [LABAC defined](p3/09-labac-defined.md) | full | 4/1/4 | 4/4 | yes | yes |
| 3.10 | [Mapping roles to attributes](p3/10-mapping-roles-to-attributes.md) | full | 5/2/5 | 4/4 | yes | yes |
| 3.11 | [RLS against LABAC](p3/11-rls-against-labac.md) | full | 6/4/6 | 3/3 | yes | yes |
| 3.12 | [Declaring levels in the schema](p3/12-declaring-levels-in-the-schema.md) | full | 6/5/6 | 4/4 | yes | yes |
| 3.13 | [Column encryption](p3/13-column-encryption.md) | full | 5/2/5 | 4/4 | yes | yes |
| 3.14 | [Filtering input and output](p3/14-filtering-input-and-output.md) | full | 9/6/9 | 4/4 | yes | yes |
| 3.15 | [Key rotation, revocation, recovery](p3/15-key-rotation-revocation-recovery.md) | full | 13/4/13 | 3/3 | yes | yes |
| 3.16 | [Approvals as a flow](p3/16-approvals-as-a-flow.md) | full | 3/1/3 | 4/4 | yes | yes |
| 3.17 | [Notifications](p3/17-notifications.md) | full | 3/2/3 | 3/3 | yes | yes |
| 3.18 | [Audit, and being audit-ready](p3/18-audit-and-being-audit-ready.md) | full | 3/1/3 | 4/4 | yes | yes |
| 3.19 | [Verified](p3/19-verified.md) | full | 53/32/53 | 3/3 | yes | yes |

*Examples: written / tested / total. Tested is run against the thing it is about - a check that runs in CI, or a run on a real cluster. An example written for a lab nobody has is written and not tested. Figures: drawn / total.*

