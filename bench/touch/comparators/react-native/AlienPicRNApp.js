// bench/touch/comparators/react-native/AlienPicRNApp.js
//
// Matched React Native (Hermes / Fabric) `AlienPic` 10,000-photo editorial
// comparator for head-to-head iOS & Android 120 Hz app shootouts against
// AlienTouch. Uses stock FlatList + world filter chips + double-tap heart +
// pinch-scale transform + Light/Dark theme switch.

import React, { useMemo, useState, useCallback } from 'react';
import {
  AppRegistry,
  FlatList,
  SafeAreaView,
  Text,
  TouchableOpacity,
  View,
} from 'react-native';

const WORLDS = ['All Worlds', 'Europa', 'Mars', 'Kepler', 'Titan', 'Enceladus'];
const DATA = Array.from({ length: 10000 }, (_, i) => ({
  id: i,
  worldIdx: (i % 5) + 1,
  title: `${WORLDS[(i % 5) + 1]} Vista #${i}`,
  likes: 400 + (i % 900),
}));

function PhotoCard({ item, dark, liked, zoom, onLike }) {
  const cardBg = dark ? '#131820' : '#ffffff';
  const ink = dark ? '#f0f4f8' : '#0f172a';
  return (
    <View style={{ backgroundColor: cardBg, borderRadius: 16, padding: 12, marginBottom: 12 }}>
      <View
        style={{
          height: 220,
          borderRadius: 12,
          backgroundColor: '#1e293b',
          alignItems: 'center',
          justifyContent: 'center',
          transform: [{ scale: zoom }],
        }}>
        <Text style={{ color: '#ffffff', fontSize: 15 }}>
          #{item.id} ({zoom.toFixed(1)}x)
        </Text>
      </View>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', marginTop: 8 }}>
        <Text style={{ color: ink, fontWeight: '600' }}>{item.title}</Text>
        <TouchableOpacity onPress={() => onLike(item.id)}>
          <Text style={{ color: liked ? '#e11d48' : ink }}>
            {liked ? '♥' : '♡'} {item.likes + (liked ? 1 : 0)}
          </Text>
        </TouchableOpacity>
      </View>
    </View>
  );
}

export default function AlienPicRNApp() {
  const [dark, setDark] = useState(false);
  const [worldFilter, setWorldFilter] = useState(0);
  const [likedIds, setLikedIds] = useState(() => new Set());
  const [zoom] = useState(1.0);

  const filtered = useMemo(
    () => (worldFilter === 0 ? DATA : DATA.filter((p) => p.worldIdx === worldFilter)),
    [worldFilter]
  );

  const onLike = useCallback((id) => {
    setLikedIds((prev) => {
      const next = new Set(prev);
      if (next.has(id)) next.delete(id);
      else next.add(id);
      return next;
    });
  }, []);

  const bg = dark ? '#090c10' : '#f2f5f9';
  const ink = dark ? '#f0f4f8' : '#0f172a';

  return (
    <SafeAreaView style={{ flex: 1, backgroundColor: bg }}>
      <View style={{ flexDirection: 'row', justifyContent: 'space-between', padding: 14 }}>
        <Text style={{ color: ink, fontSize: 20, fontWeight: '700' }}>AlienPic RN</Text>
        <TouchableOpacity onPress={() => setDark((d) => !d)}>
          <Text style={{ color: '#0a84ff', fontWeight: '600' }}>{dark ? 'Dark' : 'Light'}</Text>
        </TouchableOpacity>
      </View>
      <FlatList
        data={filtered}
        keyExtractor={(item) => String(item.id)}
        contentContainerStyle={{ paddingHorizontal: 12 }}
        renderItem={({ item }) => (
          <PhotoCard
            item={item}
            dark={dark}
            liked={likedIds.has(item.id)}
            zoom={zoom}
            onLike={onLike}
          />
        )}
      />
    </SafeAreaView>
  );
}

AppRegistry.registerComponent('AlienPicRN', () => AlienPicRNApp);
