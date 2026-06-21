-- ============================================================
-- UrsaHealth_CandidateCase.sql
-- Candidate Response
-- ============================================================

/****************************************************************
QUESTION 1

What do you think the "final action" paid amount for this claim is?

Answer:

The claim appears to have undergone a standard claim adjustment
cycle consisting of:

1. Original Claim (2239G230928)
2. Reversal (2239G230928R1)
3. Adjustment (2239G230928A1)

The dataset clearly contains duplicate records. Before calculating
the final action amount, duplicate transactions should be removed.
The repeated reversal and adjustment records appear to be
duplicate loads rather than legitimate business events because
they contain identical values across all available fields.

After deduplication:

Original Claim:
47.25
22.92
112.31
84.22
84.22
-----

350.92

Reversal:
-47.25
-22.92
-112.31
-84.22
-84.22
------

-350.92

Adjustment:
47.25
22.92
112.31
84.22
84.22
-----

350.92

Final Action:
350.92 - 350.92 + 350.92 = 350.92

Final Action Paid Amount = $350.92
****************************************************************/

/****************************************************************
QUESTION 2

Write a SELECT query against raw_claim_trx that returns:

1. Transaction ID
2. Claim Service Line Item ID
3. Claim Header ID
4. Service Line Item Paid Amount (Final Action)
5. Claim Header Paid Amount (Final Action)

Approach:

* Remove adjustment/reversal suffixes from claim numbers to
  derive a base claim number.
* Construct a Transaction ID.
* Remove duplicate transactions.
* Construct Service Line Item IDs.
* Construct Claim Header IDs.
* Aggregate transactional amounts to final action values.
  ****************************************************************/

WITH base_claims AS (

```
SELECT
    member_num,
    servdt,
    proc_cd,
    claim_num,
    line_num,
    trxdt,
    paid_amt,

    CASE
        WHEN RIGHT(claim_num, 2) IN ('R1', 'A1')
            THEN LEFT(claim_num, LENGTH(claim_num) - 2)
        ELSE claim_num
    END AS base_claim_num

FROM raw_claim_trx
```

),

identified AS (

```
SELECT

    *,

    CONCAT(
        claim_num, '|',
        COALESCE(CAST(line_num AS VARCHAR), 'NULL'), '|',
        proc_cd, '|',
        servdt, '|',
        trxdt, '|',
        paid_amt
    ) AS transaction_id,

    CONCAT(
        base_claim_num, '|',
        line_num
    ) AS claim_service_line_item_id,

    base_claim_num AS claim_header_id

FROM base_claims
```

),

deduped AS (

```
SELECT *

FROM (

    SELECT
        *,
        ROW_NUMBER() OVER (
            PARTITION BY transaction_id
            ORDER BY trxdt
        ) AS rn

    FROM identified

) x

WHERE rn = 1
```

)

SELECT

```
transaction_id,

claim_service_line_item_id,

claim_header_id,

SUM(paid_amt) OVER (
    PARTITION BY claim_service_line_item_id
) AS service_line_item_paid_amount,

SUM(paid_amt) OVER (
    PARTITION BY claim_header_id
) AS claim_header_paid_amount
```

FROM deduped;

/****************************************************************
QUESTION 3

How would you generate the identifiers when line numbers
are missing?

Answer:

Claim Header ID:

```
base_claim_num
```

Since all transactions associated with a claim ultimately
belong to the same claim header, the base claim number
continues to uniquely identify the claim header.

Transaction ID:

```
claim_num
+ proc_cd
+ servdt
+ trxdt
+ paid_amt
```

This preserves the ability to identify and remove duplicate
transaction records.

Claim Service Line Item ID:

```
base_claim_num
+ proc_cd
+ servdt
```

Example:

Claim Number: 7352E795832
Procedure Code: 90658
Service Date: 20220112

Claim Service Line Item ID:

```
7352E795832|90658|20220112
```

This surrogate key allows original, reversal, and adjustment
transactions to be grouped together even when the source
system failed to provide a line number.
****************************************************************/

/****************************************************************
QUESTION 4

To what extent is the integrity of the dataset harmed by the
absence of line numbers?

Answer:

The absence of line numbers introduces risk but does not make
the dataset unusable.

For many claims, a surrogate Service Line Item ID based on:

```
Base Claim Number
+ Procedure Code
+ Service Date
```

will correctly identify service lines and produce accurate
final action amounts.

However, inaccuracies may occur when multiple service lines
share the same procedure code and service date within a
single claim.

Example:

Claim A

Line 1:
99213
20220112

Line 2:
99213
20220112

Without line numbers, these become indistinguishable.

If only one of these service lines is subsequently adjusted
or reversed, it may be impossible to accurately associate
transactions with the correct service line.

As a result:

* Service-line-level financial amounts may be inaccurate.
* Transaction matching may become ambiguous.
* Distinct services may be incorrectly merged.

Claim-header-level financial totals are generally less
affected because all service lines continue to roll up to
the same claim.

To quantify the impact, I would also create a data-quality
assessment identifying:

1. The percentage of records missing line numbers.
2. Potential service-line collisions.
3. Claims containing multiple occurrences of the same
   procedure code on the same service date.

This would allow stakeholders to understand the level of
confidence associated with the resulting final action data.
****************************************************************/
