-- SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
        test.it("indexes all 201 comments from one complete Work snapshot per version", function()
            local h=fixture.board()
            local id=create(h,"Complete comments")
            for first = 1, 201, 100 do
                local comments = {}
                for n = first, math.min(first + 99, 201) do
                    comments[#comments + 1] = { op = "comment", item = id, body = "comment-" .. n .. "-complete" }
                end
                local applied = fixture.apply(h, comments)
                test.eq(#applied.outcomes, #comments)
                for _, outcome in ipairs(applied.outcomes) do test.eq(outcome.status, "applied") end
            end
            activate(h)
            local kb=call(h,"status",{}).kb_id
            local db=assert(sql.get("app:db"))
            local docs=assert(db:query("SELECT content,version FROM app_kb_doc WHERE kb_id=$1",{kb}));db:release()
            test.eq(#docs,1)
            for n=1,201 do test.not_nil(docs[1].content:find("comment-"..n.."-complete",1,true),"missing comment "..n) end
            fixture.apply(h,{{op="comment",item=id,body="new-comment-complete"}})
            settle(h)
            db=assert(sql.get("app:db"))
            local updated=assert(db:query("SELECT content,version FROM app_kb_doc WHERE kb_id=$1",{kb}))[1];db:release()
            test.is_true(updated.version~=docs[1].version)
            for n=1,201 do test.not_nil(updated.content:find("comment-"..n.."-complete",1,true)) end
            test.not_nil(updated.content:find("new-comment-complete",1,true))
            settle(h)
            db=assert(sql.get("app:db"))
            test.eq(assert(db:query("SELECT content FROM app_kb_doc WHERE kb_id=$1",{kb}))[1].content,updated.content);db:release()
        end)
