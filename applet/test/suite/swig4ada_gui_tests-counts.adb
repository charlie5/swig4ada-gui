with
     swig4ada_GUI.Counts,

     ada.Characters.latin_1;


package body swig4ada_GUI_Tests.Counts
is
   use
        Ahven,
        swig4ada_GUI.Counts,

        ada.Characters.latin_1;



   procedure add_Test
   is
      the_Counts : Maps.Map;
   begin
      add ("b", To => the_Counts);
      add ("a", To => the_Counts);
      add ("b", To => the_Counts);

      assert (the_Counts ("a") = 1,             "'a' is counted" & Natural'Image (the_Counts ("a")) & " ... failed !");
      assert (the_Counts ("b") = 2,             "'b' is counted" & Natural'Image (the_Counts ("b")) & " ... failed !");
      assert (Total (the_Counts) = 3,           "the total is"   & Total (the_Counts)'Image & " ... failed !");
      assert (Total (Maps.empty_Map) = 0,       "the total of none ... failed !");
   end add_Test;



   procedure Image_Test
   is
      the_Counts : Maps.Map;
   begin
      add ("b",                                       To => the_Counts);
      add ("b",                                       To => the_Counts);
      add ("m.i: Warning 861: Unable to bind 'f'.",   To => the_Counts);

      assert (Image (the_Counts) =   "2" & HT & "b"                                      & LF     -- In the order of the names.
                                   & "1" & HT & "m.i: Warning 861: Unable to bind 'f'." & LF,
              "the image is '" & Image (the_Counts) & "' ... failed !");

      assert (Image (Maps.empty_Map) = "",                         "the image of none ... failed !");
      assert (Maps."=" (Value (Image (the_Counts)), the_Counts),   "the counts are not those of their image ... failed !");
   end Image_Test;



   procedure Value_Test
   is
      the_Counts : constant Maps.Map := Value (  "2" & HT & "two"            & LF
                                               & "x" & HT & "not"            & LF     -- Of no count,
                                               & "0" & HT & "none"           & LF     -- or none,
                                               & "3 no tab"                  & LF     -- or no tab,
                                               &       HT & "blank"          & LF
                                               & ""                          & LF     -- and a blank line are passed over.
                                               & "1" & HT & "a" & HT & "b"   & LF     -- A name may have a tab,
                                               & "4" & HT & "last");                  -- and the last line no line end.
   begin
      assert (Natural (the_Counts.Length) = 3,   "there are" & the_Counts.Length'Image & " names ... failed !");
      assert (the_Counts ("two") = 2,            "'two' ... failed !");
      assert (the_Counts ("a" & HT & "b") = 1,   "'a b' ... failed !");
      assert (the_Counts ("last") = 4,           "'last' ... failed !");
      assert (Value ("").is_Empty,               "the counts of no image ... failed !");
   end Value_Test;



   overriding
   procedure initialize (T : in out Test)
   is
   begin
      T.set_Name ("Counts Tests");

      Framework.add_test_Routine (T, add_Test  'Access, "add Test");
      Framework.add_test_Routine (T, Image_Test'Access, "Image Test");
      Framework.add_test_Routine (T, Value_Test'Access, "Value Test");
   end initialize;


end swig4ada_GUI_Tests.Counts;
