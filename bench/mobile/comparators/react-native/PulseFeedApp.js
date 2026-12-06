// bench/mobile/comparators/react-native/PulseFeedApp.js
//
// Standalone React Native `pulse_feed` comparator for the docs/EXP-MOBILE.md
// §9 matched device benchmark (iPhone + Pixel 120 Hz). Uses the stock React
// Native FlatList API over the same 10,000-row virtualized feed + header +
// filter Switch + search TextInput + row-tap bump counter.
//
// This file is a source-only scaffold. It is NOT built by the Linux
// prototype benchmark runner; see bench_build.aln for the Metro / Hermes
// bundle + device/emulator install path that produces real device numbers.

import React, { useState, useCallback } from 'react';
import {
  AppRegistry,
  FlatList,
  SafeAreaView,
  Switch,
  Text,
  TextInput,
  TouchableOpacity,
  View,
} from 'react-native';

const ROW_HEIGHT = 40;

function PulseRow({ idx, bumped, onBump }) {
  return (
    <TouchableOpacity
      onPress={idx === 0 ? onBump : undefined}
      style={{ height: ROW_HEIGHT, paddingHorizontal: 12, justifyContent: 'center' }}
    >
      <Text>{idx === 0 ? `Likes: ${bumped}` : `Pulse ${idx}`}</Text>
    </TouchableOpacity>
  );
}

export default function PulseFeedApp() {
  const [bumped, setBumped] = useState(0);
  const [filterOn, setFilterOn] = useState(true);
  const [query, setQuery] = useState('');

  const data = React.useMemo(
    () => new Array(10000).fill(0).map((_, i) => ({ id: i })),
    []
  );
  const keyExtractor = useCallback(item => String(item.id), []);
  const onBump = useCallback(() => setBumped(b => b + 1), []);
  const renderItem = useCallback(
    ({ item }) => <PulseRow idx={item.id} bumped={bumped} onBump={onBump} />,
    [bumped, onBump]
  );
  const getItemLayout = useCallback(
    (_, index) => ({ length: ROW_HEIGHT, offset: ROW_HEIGHT * index, index }),
    []
  );

  return (
    <SafeAreaView style={{ flex: 1 }}>
      <Text style={{ fontWeight: 'bold', padding: 12 }}>
        Pulse Feed ({bumped} likes)
      </Text>
      <View style={{ padding: 12 }}>
        <Switch value={filterOn} onValueChange={setFilterOn} />
      </View>
      <TextInput
        placeholder="Search"
        value={query}
        onChangeText={setQuery}
        style={{ margin: 12, padding: 8, borderWidth: 1 }}
      />
      <FlatList
        data={data}
        keyExtractor={keyExtractor}
        renderItem={renderItem}
        getItemLayout={getItemLayout}
        initialNumToRender={16}
        windowSize={5}
      />
    </SafeAreaView>
  );
}

AppRegistry.registerComponent('PulseFeedApp', () => PulseFeedApp);
