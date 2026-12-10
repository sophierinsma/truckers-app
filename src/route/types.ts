// A point on the map, such as a customer stop or a truck stop café.
export type Place = {
  id: string;
  name: string;
  latitude: number;
  longitude: number;
  // 'break' for a planned rest stop between customers. Customer stops leave this out.
  kind?: 'break';
};

// A position on the map without a name.
export type Coordinate = {
  latitude: number;
  longitude: number;
};
