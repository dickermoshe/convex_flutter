import 'package:extension_type_unions/extension_type_unions.dart';

Union2<A, B> union2<A, B>(dynamic a) {
  if (a is A) {
    return Union2.in1(a);
  }
  if (a is B) {
    return Union2.in2(a);
  }
  throw Exception("$a is not of type $A or $B");
}

Union3<A, B, C> union3<A, B, C>(dynamic a) {
  if (a is A) {
    return Union3.in1(a);
  }
  if (a is B) {
    return Union3.in2(a);
  }
  if (a is C) {
    return Union3.in3(a);
  }
  throw Exception("$a is not of type $A or $B or $C");
}

Union4<A, B, C, D> union4<A, B, C, D>(dynamic a) {
  if (a is A) {
    return Union4.in1(a);
  }
  if (a is B) {
    return Union4.in2(a);
  }
  if (a is C) {
    return Union4.in3(a);
  }
  if (a is D) {
    return Union4.in4(a);
  }
  throw Exception("$a is not of type $A or $B or $C or $D");
}

Union5<A, B, C, D, E> union5<A, B, C, D, E>(dynamic a) {
  if (a is A) {
    return Union5.in1(a);
  }
  if (a is B) {
    return Union5.in2(a);
  }
  if (a is C) {
    return Union5.in3(a);
  }
  if (a is D) {
    return Union5.in4(a);
  }
  if (a is E) {
    return Union5.in5(a);
  }
  throw Exception("$a is not of type $A or $B or $C or $D or $E");
}

Union6<A, B, C, D, E, F> union6<A, B, C, D, E, F>(dynamic a) {
  if (a is A) {
    return Union6.in1(a);
  }
  if (a is B) {
    return Union6.in2(a);
  }
  if (a is C) {
    return Union6.in3(a);
  }
  if (a is D) {
    return Union6.in4(a);
  }
  if (a is E) {
    return Union6.in5(a);
  }
  if (a is F) {
    return Union6.in6(a);
  }
  throw Exception("$a is not of type $A or $B or $C or $D or $E or $F");
}

Union7<A, B, C, D, E, F, G> union7<A, B, C, D, E, F, G>(dynamic a) {
  if (a is A) {
    return Union7.in1(a);
  }
  if (a is B) {
    return Union7.in2(a);
  }
  if (a is C) {
    return Union7.in3(a);
  }
  if (a is D) {
    return Union7.in4(a);
  }
  if (a is E) {
    return Union7.in5(a);
  }
  if (a is F) {
    return Union7.in6(a);
  }
  if (a is G) {
    return Union7.in7(a);
  }
  throw Exception("$a is not of type $A or $B or $C or $D or $E or $F or $G");
}

Union8<A, B, C, D, E, F, G, H> union8<A, B, C, D, E, F, G, H>(dynamic a) {
  if (a is A) {
    return Union8.in1(a);
  }
  if (a is B) {
    return Union8.in2(a);
  }
  if (a is C) {
    return Union8.in3(a);
  }
  if (a is D) {
    return Union8.in4(a);
  }
  if (a is E) {
    return Union8.in5(a);
  }
  if (a is F) {
    return Union8.in6(a);
  }
  if (a is G) {
    return Union8.in7(a);
  }
  if (a is H) {
    return Union8.in8(a);
  }
  throw Exception(
    "$a is not of type $A or $B or $C or $D or $E or $F or $G or $H",
  );
}

Union9<A, B, C, D, E, F, G, H, I> union9<A, B, C, D, E, F, G, H, I>(dynamic a) {
  if (a is A) {
    return Union9.in1(a);
  }
  if (a is B) {
    return Union9.in2(a);
  }
  if (a is C) {
    return Union9.in3(a);
  }
  if (a is D) {
    return Union9.in4(a);
  }
  if (a is E) {
    return Union9.in5(a);
  }
  if (a is F) {
    return Union9.in6(a);
  }
  if (a is G) {
    return Union9.in7(a);
  }
  if (a is H) {
    return Union9.in8(a);
  }
  if (a is I) {
    return Union9.in9(a);
  }
  throw Exception(
    "$a is not of type $A or $B or $C or $D or $E or $F or $G or $H or $I",
  );
}
