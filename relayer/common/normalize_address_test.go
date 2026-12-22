package common

import (
	"encoding/hex"
	"testing"

	"github.com/stretchr/testify/require"
)

func TestNormalizeTo32BytesOddLengthHex(t *testing.T) {
	got := NormalizeTo32Bytes("0x2")
	require.Len(t, got, 32)
	require.Equal(t, "0000000000000000000000000000000000000000000000000000000000000002", hex.EncodeToString(got))

	gotUpper := NormalizeTo32Bytes("0Xabc")
	require.Len(t, gotUpper, 32)
	require.Equal(t, "0000000000000000000000000000000000000000000000000000000000000abc", hex.EncodeToString(gotUpper))
}
