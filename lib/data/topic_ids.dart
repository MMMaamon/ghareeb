/// Stable keys shared by stored posts, community navigation and topic labels.
abstract final class TopicId {
  static const work = 'work';
  static const relations = 'relations';
  static const mind = 'mind';
  static const money = 'money';
  static const life = 'life';
}

const topicIds = <String>{
  TopicId.work,
  TopicId.relations,
  TopicId.mind,
  TopicId.money,
  TopicId.life,
};
