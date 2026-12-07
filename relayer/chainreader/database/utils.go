package database

import (
	"github.com/smartcontractkit/chainlink-common/pkg/types/query"
	"github.com/smartcontractkit/chainlink-framework/chains/jsonbquery"
)

// sqlConditionBuilder translates query expressions into conditions over the events table.
var sqlConditionBuilder = jsonbquery.Builder{
	// Detect and normalize millisecond timestamps if there is any.
	// Sui use ms since epoch, while DB expects seconds.
	// Using 9_999_999_999 (~year 2286) as a cutoff: anything larger is clearly ms.
	NormalizeTimestamp: func(ts uint64) uint64 {
		if ts > 9_999_999_999 {
			return ts / 1000
		}
		return ts
	},
}

// BuildSQLCondition returns a SQL condition for expr. See jsonbquery.Builder.Condition.
func BuildSQLCondition(expr query.Expression, args *[]any, argCount *int) (string, error) {
	return sqlConditionBuilder.Condition(expr, args, argCount)
}
